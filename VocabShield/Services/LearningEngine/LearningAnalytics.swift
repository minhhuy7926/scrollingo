import Foundation

/// Tóm tắt một kỹ năng trên toàn thư viện từ vựng (§16 Learning Analytics).
public struct SkillAnalyticsSummary: Codable, Equatable, Sendable, Identifiable {
    public var id: String { skill.rawValue }
    public let skill: VocabularySkillKind
    public let assessedWordsCount: Int
    public let averageScore: Int?

    public var statusLabel: String {
        guard assessedWordsCount > 0, let averageScore else {
            return SkillAssessmentStatus.unassessed.displayTitle
        }
        return "\(averageScore)%"
    }

    public init(
        skill: VocabularySkillKind,
        assessedWordsCount: Int,
        averageScore: Int?
    ) {
        self.skill = skill
        self.assessedWordsCount = assessedWordsCount
        self.averageScore = averageScore
    }
}

/// Báo cáo phân tích học tập thực chất dựa 100% trên dữ liệu SwiftData (§16).
/// Tuyệt đối không bịa số liệu: tỷ lệ thiếu mẫu (< 3 lượt hợp lệ) trả `nil` để hiển thị "Đang thu thập dữ liệu".
public struct LearningAnalyticsReport: Codable, Equatable, Sendable {
    public let learnedWordsCount: Int
    public let trulyRememberedCount: Int
    public let masteredWordsCount: Int
    public let dueWordsCount: Int
    public let overdueWordsCount: Int
    public let firstTryActiveRecallRate: Double?
    public let retention7DayRate: Double?
    public let retention30DayRate: Double?
    public let skillSummaries: [SkillAnalyticsSummary]
    public let strongestSkill: VocabularySkillKind?
    public let weakestSkill: VocabularySkillKind?
    public let totalStudySeconds: Int
    public let completedSessionsCount: Int
    public let shieldQuizCompletionRate: Double?

    public init(
        learnedWordsCount: Int,
        trulyRememberedCount: Int,
        masteredWordsCount: Int,
        dueWordsCount: Int,
        overdueWordsCount: Int,
        firstTryActiveRecallRate: Double?,
        retention7DayRate: Double?,
        retention30DayRate: Double?,
        skillSummaries: [SkillAnalyticsSummary],
        strongestSkill: VocabularySkillKind?,
        weakestSkill: VocabularySkillKind?,
        totalStudySeconds: Int,
        completedSessionsCount: Int,
        shieldQuizCompletionRate: Double?
    ) {
        self.learnedWordsCount = learnedWordsCount
        self.trulyRememberedCount = trulyRememberedCount
        self.masteredWordsCount = masteredWordsCount
        self.dueWordsCount = dueWordsCount
        self.overdueWordsCount = overdueWordsCount
        self.firstTryActiveRecallRate = firstTryActiveRecallRate
        self.retention7DayRate = retention7DayRate
        self.retention30DayRate = retention30DayRate
        self.skillSummaries = skillSummaries
        self.strongestSkill = strongestSkill
        self.weakestSkill = weakestSkill
        self.totalStudySeconds = totalStudySeconds
        self.completedSessionsCount = completedSessionsCount
        self.shieldQuizCompletionRate = shieldQuizCompletionRate
    }

    public static func formattedRate(_ rate: Double?) -> String {
        guard let rate else { return "Đang thu thập dữ liệu" }
        let pct = max(0, min(100, Int((rate * 100.0).rounded())))
        return "\(pct)%"
    }

    public var formattedStudyDuration: String {
        guard totalStudySeconds > 0 else { return "0 phút" }
        let totalMinutes = max(1, Int((Double(totalStudySeconds) / 60.0).rounded()))
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return mins > 0 ? "\(hours)g \(mins)p" : "\(hours) giờ"
        }
        return "\(totalMinutes) phút"
    }

    public static let empty = LearningAnalyticsReport(
        learnedWordsCount: 0,
        trulyRememberedCount: 0,
        masteredWordsCount: 0,
        dueWordsCount: 0,
        overdueWordsCount: 0,
        firstTryActiveRecallRate: nil,
        retention7DayRate: nil,
        retention30DayRate: nil,
        skillSummaries: VocabularySkillKind.allCases.map {
            SkillAnalyticsSummary(skill: $0, assessedWordsCount: 0, averageScore: nil)
        },
        strongestSkill: nil,
        weakestSkill: nil,
        totalStudySeconds: 0,
        completedSessionsCount: 0,
        shieldQuizCompletionRate: nil
    )
}

/// Bộ tổng hợp chỉ số Learning Analytics trực tiếp từ từ vựng & `ReviewRecord` (§16).
public enum LearningAnalytics {
    public static let minimumSampleCountForRate = 3

    public static func buildReport(
        libraryWords: [VocabularyWord],
        reviews: [ReviewRecord],
        now: Date = Date()
    ) -> LearningAnalyticsReport {
        var seenIDs = Set<UUID>()
        let uniqueWords = libraryWords.filter { seenIDs.insert($0.id).inserted }
        let learnedWords = uniqueWords.filter { $0.memoryLevel != .newWord }

        let trulyRememberedCount = learnedWords.filter {
            ($0.memoryLevel == .solid || $0.memoryLevel == .mastered) && !$0.isFlaggedForExtraReview
        }.count
        let masteredCount = learnedWords.filter { $0.memoryLevel == .mastered }.count
        let overdueCutoff = now.addingTimeInterval(-24 * 3600.0)
        let dueWordsCount = learnedWords.filter { $0.nextReviewAt <= now }.count
        let overdueWordsCount = learnedWords.filter { $0.nextReviewAt <= overdueCutoff }.count

        // 1. Tính tỷ lệ Active Recall đúng ngay lần đầu, nhớ sau 7 ngày & nhớ sau 30 ngày (yêu cầu >= 3 mẫu)
        var recallAttempts = 0
        var recallFirstTryPasses = 0
        var ret7Attempts = 0
        var ret7Passes = 0
        var ret30Attempts = 0
        var ret30Passes = 0

        var shieldReviews = 0
        var shieldSuccesses = 0
        var totalStudySeconds = 0
        var sessionKeys = Set<String>()

        for record in reviews {
            totalStudySeconds += max(0, Int(record.timeTakenSeconds.rounded()))
            if let sid = record.sessionID {
                sessionKeys.insert(sid.uuidString)
            } else {
                let dayKey = Int(record.reviewedAt.timeIntervalSince1970 / 1800) // nhóm mỗi cụm 30 phút cho dữ liệu cũ chưa có sessionID
                let sType = record.sessionTypeRaw ?? "daily"
                sessionKeys.insert("\(sType)_\(dayKey)")
            }

            if record.sessionTypeRaw == "shieldUnlock" {
                shieldReviews += 1
                if record.resultTypeRaw == ReviewResultType.correctFirstTry.rawValue
                    || record.resultTypeRaw == ReviewResultType.correctWithHint.rawValue
                    || record.resultTypeRaw == ReviewResultType.correctAfterReveal.rawValue {
                    shieldSuccesses += 1
                }
            }

            let isEligibleRecall: Bool = {
                if let exRaw = record.exerciseTypeRaw, let kind = LearningExerciseKind(rawValue: exRaw) {
                    return kind.isEligibleActiveRecall
                }
                return record.stageRaw == LearningStageType.writing.rawValue
            }()
            guard isEligibleRecall else { continue }

            recallAttempts += 1
            let isFirstTry = (record.resultTypeRaw == ReviewResultType.correctFirstTry.rawValue)
            if isFirstTry {
                recallFirstTryPasses += 1
            }

            let scheduled = record.isScheduledReview ?? true
            guard scheduled else { continue }

            let ageDaysFromLearned: Double = {
                if let learnedAt = record.word?.learnedAt {
                    return max(0, record.reviewedAt.timeIntervalSince(learnedAt) / 86400.0)
                }
                return 0
            }()
            if let prevInterval = record.previousIntervalDays {
                if prevInterval >= 7 {
                    ret7Attempts += 1
                    if isFirstTry { ret7Passes += 1 }
                }
                if prevInterval >= 30 || (prevInterval >= 14 && ageDaysFromLearned >= 25.0) {
                    ret30Attempts += 1
                    if isFirstTry { ret30Passes += 1 }
                }
            } else {
                if ageDaysFromLearned >= 7.0 {
                    ret7Attempts += 1
                    if isFirstTry { ret7Passes += 1 }
                }
                if ageDaysFromLearned >= 30.0 {
                    ret30Attempts += 1
                    if isFirstTry { ret30Passes += 1 }
                }
            }
        }

        let firstTryRate: Double? = recallAttempts >= minimumSampleCountForRate
            ? Double(recallFirstTryPasses) / Double(recallAttempts)
            : nil
        let retention7Rate: Double? = ret7Attempts >= minimumSampleCountForRate
            ? Double(ret7Passes) / Double(ret7Attempts)
            : nil
        let retention30Rate: Double? = ret30Attempts >= minimumSampleCountForRate
            ? Double(ret30Passes) / Double(ret30Attempts)
            : nil
        let shieldRate: Double? = shieldReviews >= minimumSampleCountForRate
            ? Double(shieldSuccesses) / Double(shieldReviews)
            : nil

        // 2. Hồ sơ 5 kỹ năng trên các từ thực sự đã luyện
        var scoreSums: [VocabularySkillKind: Int] = [:]
        var scoreCounts: [VocabularySkillKind: Int] = [:]

        for word in uniqueWords where word.hasPracticed || word.skillProfileJSON != nil {
            let profile = word.skillProfile
            for skill in VocabularySkillKind.allCases {
                let rec = profile[skill]
                if rec.isAssessed, let score = rec.score {
                    scoreSums[skill, default: 0] += score
                    scoreCounts[skill, default: 0] += 1
                }
            }
        }

        let summaries: [SkillAnalyticsSummary] = VocabularySkillKind.allCases.map { skill in
            let count = scoreCounts[skill] ?? 0
            let avg = count > 0 ? Int((Double(scoreSums[skill] ?? 0) / Double(count)).rounded()) : nil
            return SkillAnalyticsSummary(skill: skill, assessedWordsCount: count, averageScore: avg)
        }

        let assessedSummaries = summaries.filter { $0.assessedWordsCount > 0 && $0.averageScore != nil }
        let strongest = assessedSummaries.max(by: { ($0.averageScore ?? 0) < ($1.averageScore ?? 0) })?.skill
        let weakest = assessedSummaries.count >= 2
            ? assessedSummaries.min(by: { ($0.averageScore ?? 100) < ($1.averageScore ?? 100) })?.skill
            : nil

        return LearningAnalyticsReport(
            learnedWordsCount: learnedWords.count,
            trulyRememberedCount: trulyRememberedCount,
            masteredWordsCount: masteredCount,
            dueWordsCount: dueWordsCount,
            overdueWordsCount: overdueWordsCount,
            firstTryActiveRecallRate: firstTryRate,
            retention7DayRate: retention7Rate,
            retention30DayRate: retention30Rate,
            skillSummaries: summaries,
            strongestSkill: strongest,
            weakestSkill: weakest,
            totalStudySeconds: totalStudySeconds,
            completedSessionsCount: sessionKeys.count,
            shieldQuizCompletionRate: shieldRate
        )
    }
}
