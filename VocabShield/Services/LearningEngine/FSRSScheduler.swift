import Foundation
import SwiftData

/// Đánh giá phản hồi theo chuẩn 4 mức của FSRS (§15 & §20 Phase 3).
public enum FSRSRating: Int, Codable, Sendable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4
}

/// Bộ tham số FSRS v4.5 chuẩn hóa (17 trọng số mặc định + requestRetention = 0.90).
public struct FSRSParameters: Sendable, Equatable {
    public let weights: [Double]
    public let requestRetention: Double
    public let maximumIntervalDays: Int

    public init(
        weights: [Double] = [
            0.4072, 1.1829, 3.1262, 15.4722,
            7.2102, 0.5316, 1.0651, 0.0234,
            1.6160, 0.1544, 1.0824, 1.9813,
            0.0953, 0.2975, 2.2042, 0.2407,
            2.9466
        ],
        requestRetention: Double = 0.90,
        maximumIntervalDays: Int = 365
    ) {
        self.weights = weights.count >= 17 ? weights : FSRSParameters.standardWeights
        self.requestRetention = max(0.70, min(0.97, requestRetention))
        self.maximumIntervalDays = max(30, maximumIntervalDays)
    }

    public static let standardWeights: [Double] = [
        0.4072, 1.1829, 3.1262, 15.4722,
        7.2102, 0.5316, 1.0651, 0.0234,
        1.6160, 0.1544, 1.0824, 1.9813,
        0.0953, 0.2975, 2.2042, 0.2407,
        2.9466
    ]

    public static let `default` = FSRSParameters()
}

/// Trạng thái trí nhớ FSRS suy diễn an toàn từ `ReviewRecord` mà không cần đổi schema SwiftData.
public struct FSRSMemoryState: Codable, Equatable, Sendable {
    public let stability: Double
    public let difficulty: Double
    public let retrievability: Double
    public let scheduledReps: Int
    public let lapses: Int

    public init(
        stability: Double,
        difficulty: Double,
        retrievability: Double,
        scheduledReps: Int,
        lapses: Int
    ) {
        self.stability = stability
        self.difficulty = difficulty
        self.retrievability = retrievability
        self.scheduledReps = scheduledReps
        self.lapses = lapses
    }
}

/// Toán học FSRS & bộ lập lịch tuân thủ `SpacedRepetitionScheduling` với đầy đủ hàng rào bảo vệ Learning Engine V2.
public struct FSRSScheduler: SpacedRepetitionScheduling {
    public let parameters: FSRSParameters

    public init(parameters: FSRSParameters = .default) {
        self.parameters = parameters
    }

    // MARK: - Core FSRS Equations

    /// Xác suất nhớ lại tại thời điểm `elapsedDays` theo đường cong suy giảm FSRS v4.5.
    public static func retrievability(elapsedDays: Double, stability: Double) -> Double {
        let s = max(0.1, stability)
        let t = max(0.0, elapsedDays)
        let r = pow(1.0 + t / (9.0 * s), -1.0)
        return r.isFinite ? max(0.0, min(1.0, r)) : 0.0
    }

    /// Khoảng cách ngày ôn tiếp theo tương ứng mục tiêu `requestRetention` (mặc định 0.90 -> interval ≈ stability).
    public static func nextIntervalDays(
        stability: Double,
        requestRetention: Double,
        maxInterval: Int
    ) -> Int {
        let s = max(0.5, stability)
        let r = max(0.70, min(0.97, requestRetention))
        let raw = 9.0 * s * ((1.0 / r) - 1.0)
        guard raw.isFinite else { return 1 }
        return max(1, min(maxInterval, Int(raw.rounded())))
    }

    /// Cập nhật cặp `(Stability, Difficulty)` qua 1 lần ôn Active Recall đến hạn.
    public static func stepState(
        previous: FSRSMemoryState?,
        rating: FSRSRating,
        elapsedDays: Double,
        params: FSRSParameters = .default
    ) -> FSRSMemoryState {
        let w = params.weights
        let clampedElapsed = max(0.0, elapsedDays)
        let d0Good = clampDifficulty(w[4] - w[5] * (3.0 - 3.0))

        guard let previous else {
            let initD = clampDifficulty(w[4] - w[5] * Double(rating.rawValue - 3))
            let initS: Double
            switch rating {
            case .again: initS = max(0.5, w[0])
            case .hard:  initS = max(0.8, w[1])
            case .good:  initS = 1.0
            case .easy:  initS = max(1.5, min(4.0, w[3] * 0.2))
            }
            return FSRSMemoryState(
                stability: initS,
                difficulty: initD,
                retrievability: 1.0,
                scheduledReps: 1,
                lapses: rating == .again ? 1 : 0
            )
        }

        let currentR = retrievability(elapsedDays: clampedElapsed, stability: previous.stability)
        let rawD = previous.difficulty - w[6] * Double(rating.rawValue - 3)
        let nextD = clampDifficulty(w[7] * d0Good + (1.0 - w[7]) * rawD)

        let nextS: Double
        let nextLapses: Int
        if rating == .again {
            let forgotten = w[11]
                * pow(nextD, -w[12])
                * max(0.05, pow(previous.stability + 1.0, w[13]) - 1.0)
                * exp(w[14] * (1.0 - currentR))
            nextS = max(0.5, min(previous.stability, forgotten.isFinite ? forgotten : 1.0))
            nextLapses = previous.lapses + 1
        } else {
            let hardPenalty = (rating == .hard) ? w[15] : 1.0
            let easyBonus = (rating == .easy) ? w[16] : 1.0
            let growth = 1.0
                + exp(w[8])
                * (11.0 - nextD)
                * pow(max(0.5, previous.stability), -w[9])
                * (exp(w[10] * (1.0 - currentR)) - 1.0)
                * hardPenalty
                * easyBonus
            let rawS = previous.stability * max(1.05, growth.isFinite ? growth : 1.2)
            nextS = max(previous.stability, min(Double(params.maximumIntervalDays), rawS))
            nextLapses = previous.lapses
        }

        return FSRSMemoryState(
            stability: nextS,
            difficulty: nextD,
            retrievability: currentR,
            scheduledReps: previous.scheduledReps + 1,
            lapses: nextLapses
        )
    }

    /// Tái dựng trạng thái FSRS hiện tại từ lịch sử `ReviewRecord` của từ.
    public static func reconstructState(
        for word: VocabularyWord,
        asOf date: Date = Date(),
        params: FSRSParameters = .default
    ) -> FSRSMemoryState? {
        let chronological = word.reviewRecords.sorted { $0.reviewedAt < $1.reviewedAt }
        var state: FSRSMemoryState? = nil
        var lastRecallDate: Date? = nil

        for record in chronological {
            guard record.reviewedAt <= date else { continue }
            guard record.isScheduledReview ?? true else { continue }
            if let errorRaw = record.errorTypeRaw,
               let err = AnswerErrorType(rawValue: errorRaw),
               err == .minorTypo || err == .audioOrSpeechIssue {
                continue
            }

            let isActiveRecall: Bool = {
                if let exRaw = record.exerciseTypeRaw, let kind = LearningExerciseKind(rawValue: exRaw) {
                    return kind.isEligibleActiveRecall
                }
                return record.stageRaw == LearningStageType.writing.rawValue
            }()
            guard isActiveRecall else { continue }

            guard let result = ReviewResultType(rawValue: record.resultTypeRaw),
                  result != .selfReportedKnown else {
                continue
            }

            let rating = mapToRating(
                result: result,
                wasNewWord: state == nil,
                timeTakenSeconds: record.timeTakenSeconds
            )
            let elapsedDays: Double
            if let prevDate = lastRecallDate {
                elapsedDays = max(0.0, record.reviewedAt.timeIntervalSince(prevDate) / 86400.0)
            } else {
                elapsedDays = max(0.0, Double(record.previousIntervalDays ?? 0))
            }

            state = stepState(previous: state, rating: rating, elapsedDays: elapsedDays, params: params)
            lastRecallDate = record.reviewedAt
        }

        guard let finalState = state else {
            if word.memoryLevel != .newWord {
                let fallbackS = max(1.0, Double(max(1, word.intervalDays)))
                let anchor = word.lastReviewedAt ?? word.learnedAt ?? word.createdAt
                let elapsed = max(0.0, date.timeIntervalSince(anchor) / 86400.0)
                return FSRSMemoryState(
                    stability: fallbackS,
                    difficulty: 5.5,
                    retrievability: retrievability(elapsedDays: elapsed, stability: fallbackS),
                    scheduledReps: max(1, (word.spacedRecallSuccessCount ?? 0) + 1),
                    lapses: word.lapseCount ?? 0
                )
            }
            return nil
        }

        let anchor = lastRecallDate ?? word.lastReviewedAt ?? word.learnedAt ?? date
        let elapsedSinceLast = max(0.0, date.timeIntervalSince(anchor) / 86400.0)
        return FSRSMemoryState(
            stability: finalState.stability,
            difficulty: finalState.difficulty,
            retrievability: retrievability(elapsedDays: elapsedSinceLast, stability: finalState.stability),
            scheduledReps: finalState.scheduledReps,
            lapses: finalState.lapses
        )
    }

    // MARK: - SpacedRepetitionScheduling Conformance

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

        // Idempotency Guard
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
            case .selfReportedKnown:
                break
            }
        } else if exerciseKind == .speaking || errorType == .audioOrSpeechIssue {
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
            let lastAnchor = word.lastReviewedAt ?? word.learnedAt ?? reviewDate
            let priorState = Self.reconstructState(for: word, asOf: reviewDate, params: parameters)
            let elapsedDays = wasNewWord ? 0.0 : max(0.0, reviewDate.timeIntervalSince(lastAnchor) / 86400.0)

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
                if wasNewWord || isScheduledReview {
                    word.recordDistinctRecallContext(resolvedContextHash)
                }

                let rating = Self.mapToRating(
                    result: .correctFirstTry,
                    wasNewWord: wasNewWord,
                    timeTakenSeconds: timeTakenSeconds
                )
                let sameSession = (sessionID != nil && word.lastEscalatedSessionID == sessionID?.uuidString)

                if wasNewWord {
                    let initialState = Self.stepState(previous: nil, rating: .good, elapsedDays: 0, params: parameters)
                    let initialInterval = max(1, Self.nextIntervalDays(
                        stability: initialState.stability,
                        requestRetention: parameters.requestRetention,
                        maxInterval: parameters.maximumIntervalDays
                    ))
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
                } else if isScheduledReview && !sameSession {
                    let updatedState = Self.stepState(previous: priorState, rating: rating, elapsedDays: elapsedDays, params: parameters)
                    let computedInterval = max(
                        max(previousInterval + 1, 2),
                        Self.nextIntervalDays(
                            stability: updatedState.stability,
                            requestRetention: parameters.requestRetention,
                            maxInterval: parameters.maximumIntervalDays
                        )
                    )
                    let baseSpaced = word.spacedRecallSuccessCount ?? (
                        previousLevel == .mastered ? config.spacedRecallsForMastered :
                            (previousLevel == .solid ? config.spacedRecallsForSolid : 0)
                    )
                    let nextSpaced = baseSpaced + 1
                    word.spacedRecallSuccessCount = nextSpaced
                    word.lastSpacedPromotionAt = reviewDate
                    word.intervalDays = computedInterval
                    word.nextReviewAt = calendar.date(byAdding: .day, value: computedInterval, to: reviewDate) ?? reviewDate
                    if let sessionID {
                        word.lastEscalatedSessionID = sessionID.uuidString
                    }

                    let distinctCount = word.distinctRecallContextHashes.count
                    let canPromoteToMastered = (previousLevel == .mastered)
                        || (nextSpaced >= config.spacedRecallsForMastered
                            && distinctCount >= config.minDistinctContextsForMastered
                            && updatedState.stability >= 7.0)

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

            case .correctWithHint:
                word.correctCount += 1
                if errorType != .validAlternativeNotTarget {
                    word.hintUsageCount += 1
                }
                word.needsExtraReview = true
                if wasNewWord {
                    word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                    word.learningStatusRaw = "learning"
                    word.nextReviewAt = reviewDate
                } else if isScheduledReview {
                    let hardState = Self.stepState(previous: priorState, rating: .hard, elapsedDays: elapsedDays, params: parameters)
                    let shorterInterval = max(1, min(max(1, word.intervalDays / 2), Self.nextIntervalDays(
                        stability: hardState.stability,
                        requestRetention: parameters.requestRetention,
                        maxInterval: parameters.maximumIntervalDays
                    )))
                    word.intervalDays = shorterInterval
                    word.nextReviewAt = calendar.date(byAdding: .day, value: shorterInterval, to: reviewDate) ?? reviewDate
                } else {
                    let cappedCandidate = calendar.date(byAdding: .day, value: max(1, word.intervalDays), to: reviewDate) ?? previousNextReviewAt
                    word.nextReviewAt = min(previousNextReviewAt, cappedCandidate)
                }

            case .correctAfterReveal:
                word.needsExtraReview = true
                if wasNewWord {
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
                    if wasNewWord {
                        word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                        word.learningStatusRaw = "learning"
                    }
                } else if !wasNewWord {
                    let alreadyDemotedInSession = (sessionID != nil && word.lastDemotedSessionID == sessionID?.uuidString)
                    if !alreadyDemotedInSession {
                        let lapseState = Self.stepState(previous: priorState, rating: .again, elapsedDays: elapsedDays, params: parameters)
                        let resetInterval = max(1, min(3, Self.nextIntervalDays(
                            stability: lapseState.stability,
                            requestRetention: parameters.requestRetention,
                            maxInterval: parameters.maximumIntervalDays
                        )))
                        word.lapseCount = (word.lapseCount ?? 0) + 1
                        let steppedDown = SRSEngine.steppedDownMemoryLevel(from: previousLevel)
                        SRSEngine.applySteppedDownState(steppedDown, to: word, reviewDate: reviewDate, calendar: calendar)
                        word.intervalDays = resetInterval
                        word.nextReviewAt = calendar.date(byAdding: .day, value: resetInterval, to: reviewDate) ?? reviewDate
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

    // MARK: - Helpers

    private static func clampDifficulty(_ d: Double) -> Double {
        guard d.isFinite else { return 5.5 }
        return max(1.0, min(10.0, d))
    }

    private static func mapToRating(
        result: ReviewResultType,
        wasNewWord: Bool,
        timeTakenSeconds: Double
    ) -> FSRSRating {
        switch result {
        case .correctFirstTry:
            if !wasNewWord && timeTakenSeconds > 0.0 && timeTakenSeconds <= 3.5 {
                return .easy
            }
            return .good
        case .correctWithHint, .correctAfterReveal:
            return .hard
        case .incorrect, .revealed, .selfReportedKnown:
            return .again
        }
    }
}

// MARK: - FSRS vs Interval Ladder Experiment Comparator (§15)

public struct WordFSRSComparison: Sendable, Equatable {
    public let wordID: UUID
    public let word: String
    public let ladderIntervalDays: Int
    public let fsrsSuggestedIntervalDays: Int
    public let fsrsState: FSRSMemoryState
}

public struct FSRSComparisonReport: Sendable, Equatable {
    public let evaluatedWordsCount: Int
    public let scheduledRecallReviewsCount: Int
    public let averageLadderIntervalDays: Double
    public let averageFSRSIntervalDays: Double
    public let averagePredictedRetrievability: Double
    public let isReadyForSwitchover: Bool
    public let summaryNote: String
}

/// Công cụ so sánh định lượng giữa Interval Ladder mặc định và FSRS trên dữ liệu ôn tập thực tế (§15).
public enum FSRSExperimentComparator {
    public static func compareWord(
        _ word: VocabularyWord,
        asOf date: Date = Date(),
        params: FSRSParameters = .default
    ) -> WordFSRSComparison? {
        guard let state = FSRSScheduler.reconstructState(for: word, asOf: date, params: params) else {
            return nil
        }
        let suggested = FSRSScheduler.nextIntervalDays(
            stability: state.stability,
            requestRetention: params.requestRetention,
            maxInterval: params.maximumIntervalDays
        )
        return WordFSRSComparison(
            wordID: word.id,
            word: word.word,
            ladderIntervalDays: max(1, word.intervalDays),
            fsrsSuggestedIntervalDays: suggested,
            fsrsState: state
        )
    }

    public static func evaluateCorpus(
        words: [VocabularyWord],
        asOf date: Date = Date(),
        params: FSRSParameters = .default
    ) -> FSRSComparisonReport {
        var comparisons: [WordFSRSComparison] = []
        var scheduledRecallCount = 0

        for word in words {
            if let comp = compareWord(word, asOf: date, params: params) {
                comparisons.append(comp)
            }
            let wordScheduledCount = word.reviewRecords.filter { record in
                guard (record.isScheduledReview ?? true), record.reviewedAt <= date else { return false }
                if let exRaw = record.exerciseTypeRaw, let kind = LearningExerciseKind(rawValue: exRaw) {
                    return kind.isEligibleActiveRecall
                }
                return record.stageRaw == LearningStageType.writing.rawValue
            }.count
            scheduledRecallCount += wordScheduledCount
        }

        guard !comparisons.isEmpty else {
            return FSRSComparisonReport(
                evaluatedWordsCount: 0,
                scheduledRecallReviewsCount: scheduledRecallCount,
                averageLadderIntervalDays: 0,
                averageFSRSIntervalDays: 0,
                averagePredictedRetrievability: 0,
                isReadyForSwitchover: false,
                summaryNote: "Đang thu thập dữ liệu Active Recall đến hạn trước khi thử nghiệm chuyển đổi sang FSRS."
            )
        }

        let avgLadder = Double(comparisons.reduce(0) { $0 + $1.ladderIntervalDays }) / Double(comparisons.count)
        let avgFSRS = Double(comparisons.reduce(0) { $0 + $1.fsrsSuggestedIntervalDays }) / Double(comparisons.count)
        let avgR = comparisons.reduce(0.0) { $0 + $1.fsrsState.retrievability } / Double(comparisons.count)
        let ready = scheduledRecallCount >= 20 && comparisons.count >= 5

        let note = ready
            ? "Đã đủ dữ liệu tối thiểu (\(scheduledRecallCount) lượt Active Recall trên \(comparisons.count) từ) để so sánh A/B với FSRS."
            : "Mới có \(scheduledRecallCount) lượt Active Recall đến hạn trên \(comparisons.count) từ (cần >= 20 lượt trên >= 5 từ); giữ Interval Ladder mặc định."

        return FSRSComparisonReport(
            evaluatedWordsCount: comparisons.count,
            scheduledRecallReviewsCount: scheduledRecallCount,
            averageLadderIntervalDays: avgLadder,
            averageFSRSIntervalDays: avgFSRS,
            averagePredictedRetrievability: avgR,
            isReadyForSwitchover: ready,
            summaryNote: note
        )
    }
}
