import Foundation

/// 5 kỹ năng cấu thành hồ sơ năng lực của từng từ vựng (§6 Multi-Skill Memory Profile).
public enum VocabularySkillKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case recognition = "recognition"
    case activeRecall = "activeRecall"
    case listening = "listening"
    case contextUsage = "contextUsage"
    case pronunciation = "pronunciation"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .recognition: return "Nhận diện nghĩa"
        case .activeRecall: return "Tự nhớ chủ động"
        case .listening: return "Nghe hiểu"
        case .contextUsage: return "Dùng ngữ cảnh"
        case .pronunciation: return "Phát âm"
        }
    }

    public var iconName: String {
        switch self {
        case .recognition: return "eye.fill"
        case .activeRecall: return "bolt.fill"
        case .listening: return "headphones"
        case .contextUsage: return "text.quote"
        case .pronunciation: return "mic.fill"
        }
    }
}

/// Trạng thái đánh giá minh bạch: kỹ năng chưa có dữ liệu LUÔN là `.unassessed` (không mặc định yếu).
public enum SkillAssessmentStatus: String, Codable, Sendable {
    case unassessed = "unassessed"
    case needsPractice = "needsPractice"
    case developing = "developing"
    case strong = "strong"

    public var displayTitle: String {
        switch self {
        case .unassessed: return "Chưa đánh giá"
        case .needsPractice: return "Cần luyện thêm"
        case .developing: return "Đang tiến bộ"
        case .strong: return "Vững"
        }
    }
}

/// Bằng chứng ghi nhớ cho một kỹ năng đơn lẻ của từ vựng (§6).
public struct SkillEvidenceRecord: Codable, Equatable, Sendable {
    public var attempts: Int
    public var successes: Int
    public var score: Int?
    public var lastUpdatedAt: Date?

    public init(
        attempts: Int = 0,
        successes: Int = 0,
        score: Int? = nil,
        lastUpdatedAt: Date? = nil
    ) {
        self.attempts = max(0, attempts)
        self.successes = max(0, successes)
        self.score = score.map { max(0, min(100, $0)) }
        self.lastUpdatedAt = lastUpdatedAt
    }

    public var isAssessed: Bool {
        attempts > 0 && score != nil
    }

    public var status: SkillAssessmentStatus {
        guard isAssessed, let score else { return .unassessed }
        if score < 55 { return .needsPractice }
        if score < 80 { return .developing }
        return .strong
    }

    public var displayScoreText: String {
        guard isAssessed, let score else { return SkillAssessmentStatus.unassessed.displayTitle }
        return "\(score)%"
    }
}

/// Hồ sơ năng lực 5 kỹ năng cho từng `VocabularyWord` (lưu JSON trong `VocabularyWord.skillProfileJSON`).
public struct WordSkillProfile: Codable, Equatable, Sendable {
    public var recognition: SkillEvidenceRecord
    public var activeRecall: SkillEvidenceRecord
    public var listening: SkillEvidenceRecord
    public var contextUsage: SkillEvidenceRecord
    public var pronunciation: SkillEvidenceRecord

    public init(
        recognition: SkillEvidenceRecord = SkillEvidenceRecord(),
        activeRecall: SkillEvidenceRecord = SkillEvidenceRecord(),
        listening: SkillEvidenceRecord = SkillEvidenceRecord(),
        contextUsage: SkillEvidenceRecord = SkillEvidenceRecord(),
        pronunciation: SkillEvidenceRecord = SkillEvidenceRecord()
    ) {
        self.recognition = recognition
        self.activeRecall = activeRecall
        self.listening = listening
        self.contextUsage = contextUsage
        self.pronunciation = pronunciation
    }

    public subscript(skill: VocabularySkillKind) -> SkillEvidenceRecord {
        get {
            switch skill {
            case .recognition: return recognition
            case .activeRecall: return activeRecall
            case .listening: return listening
            case .contextUsage: return contextUsage
            case .pronunciation: return pronunciation
            }
        }
        set {
            switch skill {
            case .recognition: recognition = newValue
            case .activeRecall: activeRecall = newValue
            case .listening: listening = newValue
            case .contextUsage: contextUsage = newValue
            case .pronunciation: pronunciation = newValue
            }
        }
    }

    public var assessedSkillsCount: Int {
        VocabularySkillKind.allCases.filter { self[$0].isAssessed }.count
    }

    public var weakestAssessedSkill: VocabularySkillKind? {
        VocabularySkillKind.allCases
            .compactMap { skill -> (VocabularySkillKind, Int)? in
                guard self[skill].isAssessed, let score = self[skill].score else { return nil }
                return (skill, score)
            }
            .min(by: { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
                return lhs.0.rawValue < rhs.0.rawValue
            })?
            .0
    }

    public var strongestAssessedSkill: VocabularySkillKind? {
        VocabularySkillKind.allCases
            .compactMap { skill -> (VocabularySkillKind, Int)? in
                guard self[skill].isAssessed, let score = self[skill].score else { return nil }
                return (skill, score)
            }
            .max(by: { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
                return lhs.0.rawValue > rhs.0.rawValue
            })?
            .0
    }
}

/// Theo dõi và cập nhật chính xác từng kỹ năng dựa trên loại bài tập thực tế (§6 & §18).
/// Không bao giờ tăng tất cả điểm kỹ năng chỉ vì người dùng làm đúng một dạng bài.
public enum SkillTracker {
    private static let jsonEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let jsonDecoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public static func decode(_ json: String?) -> WordSkillProfile? {
        guard let json = json?.trimmingCharacters(in: .whitespacesAndNewlines),
              !json.isEmpty,
              let data = json.data(using: .utf8) else {
            return nil
        }
        return try? jsonDecoder.decode(WordSkillProfile.self, from: data)
    }

    public static func encode(_ profile: WordSkillProfile) -> String? {
        guard profile.assessedSkillsCount > 0,
              let data = try? jsonEncoder.encode(profile),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    /// Trả về hồ sơ 5 kỹ năng hiện tại của từ.
    /// Với dữ liệu cũ (`skillProfileJSON == nil`), chỉ dựng lại tối thiểu các kỹ năng thực sự có bằng chứng lịch sử;
    /// các kỹ năng chưa có dữ liệu (`listening`, `contextUsage`, ...) giữ nguyên trạng thái `.unassessed`.
    public static func resolvedProfile(for word: VocabularyWord) -> WordSkillProfile {
        if let stored = decode(word.skillProfileJSON) {
            return stored
        }

        var profile = WordSkillProfile()
        let fallbackDate = word.lastReviewedAt ?? word.learnedAt

        let mcFails = word.mcFailCount ?? 0
        let mcSuccesses = max(word.recognitionCorrectCount ?? 0, word.isMultipleChoicePassed ? 1 : 0)
        if word.isMultipleChoicePassed || mcSuccesses > 0 || mcFails > 0 {
            let total = mcSuccesses + mcFails
            profile.recognition = SkillEvidenceRecord(
                attempts: max(1, total),
                successes: mcSuccesses,
                score: word.isMultipleChoicePassed ? 80 : 35,
                lastUpdatedAt: fallbackDate
            )
        }

        let recallFails = word.writingFailCount ?? 0
        if word.isWritingPassed || word.isLearned || recallFails > 0 {
            let passed = word.isWritingPassed || word.isLearned
            let successes = passed ? max(1, (word.spacedRecallSuccessCount ?? 0) + 1) : 0
            profile.activeRecall = SkillEvidenceRecord(
                attempts: max(1, successes + recallFails),
                successes: successes,
                score: passed ? 80 : 35,
                lastUpdatedAt: fallbackDate
            )
        }

        let speakFails = word.speakingFailCount ?? 0
        if word.isSpeakingPassed || speakFails > 0 {
            profile.pronunciation = SkillEvidenceRecord(
                attempts: max(1, (word.isSpeakingPassed ? 1 : 0) + speakFails),
                successes: word.isSpeakingPassed ? 1 : 0,
                score: word.isSpeakingPassed ? 85 : 40,
                lastUpdatedAt: fallbackDate
            )
        }

        return profile
    }

    /// Cập nhật điểm kỹ năng mục tiêu tương ứng với từng dạng bài tập trên `word`.
    @discardableResult
    public static func recordAttempt(
        on word: VocabularyWord,
        exerciseKind: LearningExerciseKind,
        result: ReviewResultType,
        errorType: AnswerErrorType = .none,
        pronunciationAccuracy: Int? = nil,
        at reviewDate: Date = Date()
    ) -> WordSkillProfile {
        var profile = resolvedProfile(for: word)

        if result == .selfReportedKnown || exerciseKind == .familiarization {
            return profile
        }

        if errorType == .audioOrSpeechIssue {
            // Lỗi âm thanh/STT không trừ điểm kỹ năng của người học (§5 & §6)
            return profile
        }

        let baseTarget = evidenceScore(for: result, errorType: errorType)
        let didSucceed = result.isSuccess

        switch exerciseKind {
        case .familiarization:
            break

        case .recognitionMeaning:
            updateEvidence(&profile.recognition, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)

        case .recognitionContext:
            updateEvidence(&profile.recognition, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)
            updateEvidence(&profile.contextUsage, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)

        case .collocationChoice:
            updateEvidence(&profile.contextUsage, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)

        case .listeningRecognition:
            updateEvidence(&profile.listening, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)

        case .listeningDictation:
            updateEvidence(&profile.listening, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)
            updateEvidence(&profile.activeRecall, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)

        case .recallTyping, .quickRecall:
            updateEvidence(&profile.activeRecall, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)

        case .recallCloze:
            if errorType == .validAlternativeNotTarget {
                // Từ đồng nghĩa hợp lệ trong ngữ cảnh: ghi nhận Context Usage nhưng không cộng Active Recall cho từ mục tiêu
                updateEvidence(&profile.contextUsage, targetScore: 65, succeeded: true, at: reviewDate)
            } else {
                updateEvidence(&profile.contextUsage, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)
                updateEvidence(&profile.activeRecall, targetScore: baseTarget, succeeded: didSucceed, at: reviewDate)
            }

        case .deepSentenceBuilder:
            let deepScore = didSucceed ? 76 : 45
            updateEvidence(&profile.contextUsage, targetScore: deepScore, succeeded: didSucceed, at: reviewDate)

        case .speaking:
            let pronTarget: Int
            if let acc = pronunciationAccuracy {
                pronTarget = max(0, min(100, acc))
            } else {
                pronTarget = didSucceed ? 85 : 35
            }
            updateEvidence(&profile.pronunciation, targetScore: pronTarget, succeeded: didSucceed, at: reviewDate)
        }

        word.skillProfileJSON = encode(profile)
        return profile
    }

    public static func mergeProfilesJSON(_ lhsJSON: String?, _ rhsJSON: String?) -> String? {
        let lhs = decode(lhsJSON)
        let rhs = decode(rhsJSON)
        switch (lhs, rhs) {
        case (nil, nil):
            return nil
        case (let l?, nil):
            return encode(l)
        case (nil, let r?):
            return encode(r)
        case (let l?, let r?):
            var merged = WordSkillProfile()
            for skill in VocabularySkillKind.allCases {
                let a = l[skill]
                let b = r[skill]
                if a.attempts != b.attempts {
                    merged[skill] = a.attempts > b.attempts ? a : b
                } else if let aDate = a.lastUpdatedAt, let bDate = b.lastUpdatedAt, aDate != bDate {
                    merged[skill] = aDate > bDate ? a : b
                } else {
                    merged[skill] = (a.score ?? -1) >= (b.score ?? -1) ? a : b
                }
            }
            return encode(merged)
        }
    }

    private static func evidenceScore(for result: ReviewResultType, errorType: AnswerErrorType) -> Int {
        switch result {
        case .correctFirstTry:
            return 84
        case .correctWithHint:
            return 58
        case .correctAfterReveal:
            return 38
        case .incorrect, .revealed:
            return errorType == .minorTypo ? 62 : 22
        case .selfReportedKnown:
            return 0
        }
    }

    private static func updateEvidence(
        _ record: inout SkillEvidenceRecord,
        targetScore: Int,
        succeeded: Bool,
        at date: Date
    ) {
        let effectiveTarget: Int
        if record.attempts == 0 || record.score == nil {
            effectiveTarget = max(0, min(100, targetScore))
        } else if let prev = record.score {
            let boostedTarget = (succeeded && prev >= 80 && targetScore >= 84) ? min(100, targetScore + 8) : targetScore
            let blended = (Double(prev) * 0.65) + (Double(boostedTarget) * 0.35)
            effectiveTarget = max(0, min(100, Int(blended.rounded())))
        } else {
            effectiveTarget = max(0, min(100, targetScore))
        }

        record.attempts += 1
        if succeeded {
            record.successes += 1
        }
        record.score = effectiveTarget
        record.lastUpdatedAt = date
    }
}
