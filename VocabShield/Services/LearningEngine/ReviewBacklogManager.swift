import Foundation

/// Cấu hình ngưỡng tồn đọng ôn tập tập trung (§13 Review Backlog Management).
public struct ReviewBacklogConfig: Sendable, Equatable {
    public let moderateDueThreshold: Int
    public let highDueThreshold: Int
    public let overdueGraceHours: Double
    public let estimatedSecondsPerWord: Int
    public let defaultReviewBatchSize: Int
    public let moderateReviewBatchSize: Int
    public let highReviewBatchSize: Int

    public init(
        moderateDueThreshold: Int = 10,
        highDueThreshold: Int = 20,
        overdueGraceHours: Double = 24.0,
        estimatedSecondsPerWord: Int = 18,
        defaultReviewBatchSize: Int = 5,
        moderateReviewBatchSize: Int = 8,
        highReviewBatchSize: Int = 10
    ) {
        self.moderateDueThreshold = moderateDueThreshold
        self.highDueThreshold = highDueThreshold
        self.overdueGraceHours = overdueGraceHours
        self.estimatedSecondsPerWord = estimatedSecondsPerWord
        self.defaultReviewBatchSize = defaultReviewBatchSize
        self.moderateReviewBatchSize = moderateReviewBatchSize
        self.highReviewBatchSize = highReviewBatchSize
    }

    public static let `default` = ReviewBacklogConfig()
}

/// Mức độ tồn đọng ôn tập hiện tại.
public enum BacklogSeverity: String, Codable, Sendable {
    case healthy = "healthy"
    case moderate = "moderate"
    case high = "high"
}

/// Kết quả đánh giá hàng đợi ôn tập và gợi ý phiên ôn riêng (§13).
/// Tuyệt đối không khóa từ mới và không âm thầm đổi mặc định Combined Session 3+2.
public struct ReviewBacklogAssessment: Codable, Equatable, Sendable {
    public let dueCount: Int
    public let overdueCount: Int
    public let extraReviewCount: Int
    public let estimatedReviewMinutes: Int
    public let recentRecallSuccessRate: Double?
    public let severity: BacklogSeverity
    public let recommendedReviewBatchSize: Int
    public let suggestedDailyNewWordsCap: Int?
    public let advisoryTitle: String?
    public let advisorySubtitle: String?

    public init(
        dueCount: Int,
        overdueCount: Int,
        extraReviewCount: Int,
        estimatedReviewMinutes: Int,
        recentRecallSuccessRate: Double?,
        severity: BacklogSeverity,
        recommendedReviewBatchSize: Int,
        suggestedDailyNewWordsCap: Int?,
        advisoryTitle: String?,
        advisorySubtitle: String?
    ) {
        self.dueCount = dueCount
        self.overdueCount = overdueCount
        self.extraReviewCount = extraReviewCount
        self.estimatedReviewMinutes = estimatedReviewMinutes
        self.recentRecallSuccessRate = recentRecallSuccessRate
        self.severity = severity
        self.recommendedReviewBatchSize = recommendedReviewBatchSize
        self.suggestedDailyNewWordsCap = suggestedDailyNewWordsCap
        self.advisoryTitle = advisoryTitle
        self.advisorySubtitle = advisorySubtitle
    }

    public static let empty = ReviewBacklogAssessment(
        dueCount: 0,
        overdueCount: 0,
        extraReviewCount: 0,
        estimatedReviewMinutes: 0,
        recentRecallSuccessRate: nil,
        severity: .healthy,
        recommendedReviewBatchSize: 5,
        suggestedDailyNewWordsCap: nil,
        advisoryTitle: nil,
        advisorySubtitle: nil
    )
}

/// Đánh giá áp lực ôn tập thực tế từ SwiftData để gợi ý nhẹ nhàng phiên ôn khi tồn đọng tăng cao (§13).
public enum ReviewBacklogManager {
    public static func assess(
        learnedWords: [VocabularyWord],
        recentReviewRecords: [ReviewRecord] = [],
        currentDailyNewWordsLimit: Int = DailyGoalAndStreakService.defaultDailyNewWordsLimit,
        now: Date = Date(),
        config: ReviewBacklogConfig = .default
    ) -> ReviewBacklogAssessment {
        var seen = Set<UUID>()
        let uniqueLearned = learnedWords.filter { $0.memoryLevel != .newWord && seen.insert($0.id).inserted }

        let dueWords = uniqueLearned.filter { $0.nextReviewAt <= now }
        let dueCount = dueWords.count
        let overdueCutoff = now.addingTimeInterval(-config.overdueGraceHours * 3600.0)
        let overdueCount = dueWords.filter { $0.nextReviewAt <= overdueCutoff }.count
        let extraReviewCount = uniqueLearned.filter(\.isFlaggedForExtraReview).count

        let estimatedMinutes: Int
        if dueCount == 0 {
            estimatedMinutes = 0
        } else {
            let totalSeconds = dueCount * config.estimatedSecondsPerWord
            estimatedMinutes = max(1, Int((Double(totalSeconds) / 60.0).rounded(.up)))
        }

        let recallRate = computeRecentRecallSuccessRate(from: recentReviewRecords, now: now)

        let severity: BacklogSeverity
        if dueCount >= config.highDueThreshold || overdueCount >= config.highDueThreshold / 2 {
            severity = .high
        } else if dueCount >= config.moderateDueThreshold || overdueCount >= config.moderateDueThreshold / 2 {
            severity = .moderate
        } else {
            severity = .healthy
        }

        let recommendedBatch: Int
        let suggestedNewCap: Int?
        let title: String?
        let subtitle: String?

        switch severity {
        case .healthy:
            recommendedBatch = config.defaultReviewBatchSize
            suggestedNewCap = nil
            title = nil
            subtitle = nil

        case .moderate:
            recommendedBatch = config.moderateReviewBatchSize
            suggestedNewCap = currentDailyNewWordsLimit > 3 ? 3 : nil
            title = "Có \(dueCount) từ đang chờ ôn (~\(estimatedMinutes) phút)"
            if overdueCount > 0 {
                subtitle = "\(overdueCount) từ quá hạn hơn 24 giờ. Làm một phiên ôn ngắn trước sẽ giữ trí nhớ chắc hơn."
            } else {
                subtitle = "Làm một phiên ôn riêng sẽ giúp giảm tồn đọng mà vẫn học nhẹ nhàng."
            }

        case .high:
            recommendedBatch = config.highReviewBatchSize
            suggestedNewCap = currentDailyNewWordsLimit > 3 ? 3 : nil
            title = "\(dueCount) từ cần ôn · ~\(estimatedMinutes) phút"
            subtitle = "Gợi ý ưu tiên một phiên ôn tập trước, hoặc tạm giữ mức 3 từ mới/ngày."
        }

        return ReviewBacklogAssessment(
            dueCount: dueCount,
            overdueCount: overdueCount,
            extraReviewCount: extraReviewCount,
            estimatedReviewMinutes: estimatedMinutes,
            recentRecallSuccessRate: recallRate,
            severity: severity,
            recommendedReviewBatchSize: recommendedBatch,
            suggestedDailyNewWordsCap: suggestedNewCap,
            advisoryTitle: title,
            advisorySubtitle: subtitle
        )
    }

    private static func computeRecentRecallSuccessRate(
        from records: [ReviewRecord],
        now: Date
    ) -> Double? {
        let twoWeeksAgo = now.addingTimeInterval(-14 * 86400.0)
        let eligible = records.filter { record in
            guard record.reviewedAt >= twoWeeksAgo else { return false }
            if let exRaw = record.exerciseTypeRaw, let kind = LearningExerciseKind(rawValue: exRaw) {
                return kind.isEligibleActiveRecall
            }
            return record.stageRaw == LearningStageType.writing.rawValue
        }
        guard eligible.count >= 3 else { return nil }
        let hits = eligible.filter { $0.resultTypeRaw == ReviewResultType.correctFirstTry.rawValue }.count
        return Double(hits) / Double(eligible.count)
    }
}
