import Foundation

// MARK: - V31.0 / V38.0 Account Session, Auth Validation & Progress Isolation (Apple, Email, Username)

public enum AuthFieldKey: String, Sendable, Equatable {
    case displayName
    case username
    case identifier
    case email
    case password
    case confirmPassword
    case currentPassword
    case newPassword
    case confirmNewPassword
    case general
}

/// Bộ chuẩn hóa & kiểm tra hợp lệ Tên đăng nhập (`@username`), Email và Mật khẩu tham khảo kiến trúc EduPetal
public struct ScrollingoAuthValidator: Sendable {
    public static let reservedUsernames: Set<String> = [
        "admin",
        "administrator",
        "root",
        "support",
        "scrollingo",
        "vocabshield",
        "system",
        "guest",
        "null",
        "undefined",
        "moderator",
        "official",
        "staff",
        "api",
        "help"
    ]

    private init() {}

    /// Chuẩn hóa tên đăng nhập: bỏ khoảng trắng, bỏ `@` đầu chuỗi nếu có và chuyển chữ thường.
    public static func normalizeUsername(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("@") {
            cleaned.removeFirst()
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    public static func normalizeEmail(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Phân biệt định danh nhập vào là Email hay Username (`@ten` vẫn là Username; `ten@domain` là Email).
    public static func isEmailIdentifier(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let atIdx = trimmed.firstIndex(of: "@") else { return false }
        return atIdx > trimmed.startIndex
    }

    public static func validateDisplayName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "Vui lòng nhập tên hiển thị."
        }
        if trimmed.count > 80 {
            return "Tên hiển thị tối đa 80 ký tự."
        }
        return nil
    }

    public static func validateUsername(_ raw: String) -> String? {
        let normalized = normalizeUsername(raw)
        if normalized.isEmpty {
            return "Vui lòng nhập tên người dùng."
        }
        if normalized.count < 3 || normalized.count > 30 {
            return "Tên người dùng cần từ 3 đến 30 ký tự."
        }
        if normalized.range(of: #"^[a-z0-9._]+$"#, options: .regularExpression) == nil {
            return "Tên người dùng chỉ gồm chữ không dấu, số, dấu chấm hoặc gạch dưới."
        }
        if normalized.hasPrefix(".") || normalized.hasSuffix(".") {
            return "Tên người dùng không được bắt đầu hoặc kết thúc bằng dấu chấm."
        }
        if normalized.contains("..") {
            return "Tên người dùng không được chứa hai dấu chấm liên tiếp."
        }
        if reservedUsernames.contains(normalized) {
            return "Tên người dùng này được hệ thống bảo lưu. Vui lòng chọn tên khác."
        }
        return nil
    }

    public static func isValidEmailFormat(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2,
              !parts[0].isEmpty,
              parts[1].contains("."),
              !parts[1].hasPrefix("."),
              !parts[1].hasSuffix(".") else {
            return false
        }
        return !trimmed.contains(where: { $0.isWhitespace })
    }

    public static func validateEmail(_ raw: String) -> String? {
        let normalized = normalizeEmail(raw)
        if normalized.isEmpty {
            return "Vui lòng nhập địa chỉ email."
        }
        guard isValidEmailFormat(normalized) else {
            return "Địa chỉ email chưa đúng định dạng."
        }
        return nil
    }

    public static func validateLoginIdentifier(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "Vui lòng nhập tên người dùng hoặc email."
        }
        if isEmailIdentifier(trimmed) {
            return validateEmail(trimmed)
        }
        return validateUsername(trimmed)
    }

    public static func validatePassword(_ password: String) -> String? {
        if password.isEmpty {
            return "Vui lòng nhập mật khẩu."
        }
        if password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Mật khẩu không được chỉ gồm khoảng trắng."
        }
        if password.count < 8 {
            return "Mật khẩu cần tối thiểu 8 ký tự."
        }
        if password.count > 128 {
            return "Mật khẩu tối đa 128 ký tự."
        }
        return nil
    }

    public static func validateConfirmPassword(_ password: String, confirm: String) -> String? {
        if confirm.isEmpty {
            return "Vui lòng nhập lại mật khẩu."
        }
        if password != confirm {
            return "Mật khẩu nhập lại không khớp."
        }
        return nil
    }

    public static func maskEmail(_ raw: String) -> String {
        let trimmed = normalizeEmail(raw)
        let parts = trimmed.split(separator: "@")
        guard parts.count == 2 else { return trimmed }
        let name = String(parts[0])
        let domain = String(parts[1])
        let masked = name.count <= 2
            ? "\(name.prefix(1))***"
            : "\(name.prefix(1))***\(name.suffix(1))"
        return "\(masked)@\(domain)"
    }
}

public enum AuthProviderKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case guest = "guest"
    case apple = "apple"
    case google = "google"
    case email = "email"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .guest: return "Khách trên thiết bị"
        case .apple: return "Apple"
        case .google: return "Google"
        case .email: return "Tài khoản Scrollingo"
        }
    }
}

public struct AccountProfile: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let provider: AuthProviderKind
    public var displayName: String
    public var email: String?
    public var username: String?
    public let signedInAt: Date

    public init(
        id: String,
        provider: AuthProviderKind,
        displayName: String,
        email: String? = nil,
        username: String? = nil,
        signedInAt: Date = Date()
    ) {
        self.id = id
        self.provider = provider
        self.displayName = displayName
        self.email = email
        self.username = username
        self.signedInAt = signedInAt
    }

    public var primaryAccountLabel: String {
        if let username, !username.isEmpty {
            return "@\(username)"
        }
        if let email, !email.isEmpty {
            return email
        }
        return displayName
    }

    public var maskedIdentifier: String {
        if provider == .guest {
            return "Chế độ Khách (Dữ liệu trên thiết bị)"
        }
        if let username, !username.isEmpty {
            if let email, !email.isEmpty {
                return "@\(username) · \(ScrollingoAuthValidator.maskEmail(email))"
            }
            return "@\(username)"
        }
        if let email, !email.isEmpty {
            return "\(provider.displayTitle): \(ScrollingoAuthValidator.maskEmail(email))"
        }
        return provider.displayTitle
    }
}

public enum AccountAuthError: LocalizedError, Equatable, Sendable {
    case userCancelled
    case networkUnavailable
    case providerNotConfigured(provider: String, missingDetails: String)
    case appleCapabilityNotProvisioned
    case validation(field: AuthFieldKey, message: String)
    case invalidEmail
    case weakPassword
    case invalidCredentials
    case accountAlreadyExists
    case usernameAlreadyTaken

    public var fieldKey: AuthFieldKey {
        switch self {
        case .validation(let field, _):
            return field
        case .usernameAlreadyTaken:
            return .username
        case .invalidEmail, .accountAlreadyExists:
            return .email
        case .weakPassword:
            return .password
        case .invalidCredentials, .userCancelled, .networkUnavailable, .providerNotConfigured, .appleCapabilityNotProvisioned:
            return .general
        }
    }

    public var errorDescription: String? {
        switch self {
        case .userCancelled:
            return "Bạn đã hủy thao tác đăng nhập."
        case .networkUnavailable:
            return "Không có kết nối mạng. Vui lòng kiểm tra kết nối và thử lại."
        case .providerNotConfigured(let provider, let missingDetails):
            return "\(provider) chưa được cấu hình đầy đủ: \(missingDetails)"
        case .appleCapabilityNotProvisioned:
            return "Sign in with Apple chưa được cấp quyền trên Provisioning Profile hiện tại. Hãy kiểm tra capability 'Sign in with Apple' cho com.vocabshield.app hoặc đăng nhập bằng Tên người dùng / Email."
        case .validation(_, let message):
            return message
        case .invalidEmail:
            return "Địa chỉ email chưa đúng định dạng."
        case .weakPassword:
            return "Mật khẩu cần tối thiểu 8 ký tự."
        case .invalidCredentials:
            return "Tên đăng nhập/Email hoặc mật khẩu chưa chính xác."
        case .accountAlreadyExists:
            return "Email này đã được đăng ký trước đó. Nếu là tài khoản cũ, hãy chọn \"Thiết lập tên người dùng\"."
        case .usernameAlreadyTaken:
            return "Tên người dùng này đã được sử dụng. Vui lòng chọn tên khác."
        }
    }
}

public extension Notification.Name {
    static let scrollingoAccountDidChange = Notification.Name("com.vocabshield.app.accountDidChange")
}

public struct WordProgressRecordSnapshot: Codable, Equatable, Sendable {
    public let wordID: UUID
    public var memoryLevelRaw: String?
    public var learningStatusRaw: String
    public var repetitionLevel: Int
    public var intervalDays: Int
    public var correctCount: Int
    public var incorrectCount: Int
    public var hintUsageCount: Int
    public var needsExtraReview: Bool?
    public var spacedRecallSuccessCount: Int?
    public var lastSpacedPromotionAt: Date?
    public var recognitionCorrectCount: Int?
    public var selfReportedKnownAt: Date?
    public var learnedAt: Date?
    public var lastReviewedAt: Date?
    public var nextReviewAt: Date
    public var familiarizationStateRaw: String?
    public var introducedAt: Date?
    public var multipleChoicePassed: Bool?
    public var writingPassed: Bool?
    public var speakingPassed: Bool?
    // V40.0 Extended Word Progress Fields (Optional for full backward compatibility)
    public var isFavorite: Bool?
    public var lapseCount: Int?
    public var correctStreak: Int?
    public var mcFailCount: Int?
    public var writingFailCount: Int?
    public var speakingFailCount: Int?
    public var isMarkedNotRememberedInSession: Bool?
    public var lastEscalatedSessionID: String?
    // V53.0 Learning Engine V2 Fields (Optional for backward-compatible sync)
    public var distinctRecallContextHashesRaw: String?
    public var lastDemotedSessionID: String?
    public var recentExampleHistoryRaw: String?
    public var skillProfileJSON: String?
}

public struct BuiltInCollectionStateSnapshot: Codable, Equatable, Sendable {
    public let topicID: UUID
    public let stableKey: String
    public let isInMyLibrary: Bool
    public let isEnabled: Bool
    public let sortOrder: Int?
}

public struct CustomCollectionSnapshot: Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let iconName: String
    public let colorHex: String
    public let summaryText: String?
    public let cefrLevelTag: String?
    public let sortOrder: Int?
    public let isInMyLibrary: Bool
    public let isEnabled: Bool
    public let createdAt: Date
    public let wordIDs: [UUID]
}

public struct CustomWordSnapshot: Codable, Equatable, Sendable {
    public let id: UUID
    public let word: String
    public let partOfSpeech: String
    public let ipa: String
    public let ipaUK: String?
    public let ipaUS: String?
    public let ipaSource: String?
    public let vietnameseMeaning: String
    public let englishDefinition: String?
    public let exampleSentence: String
    public let exampleTranslation: String
    public let additionalExamplesRaw: String?
    public let usagePattern: String?
    public let grammarPattern: String?
    public let cefrLevel: String?
    public let topicTagsRaw: String?
    public let collocationsRaw: String?
    public let commonMistakeTip: String?
    public let registerTag: String?
    public let inSentenceExplanation: String?
    public let usageComparisonNote: String?
    public let customIllustrationFilename: String?
    public let createdAt: Date
}

public struct ReviewRecordSnapshot: Codable, Equatable, Sendable {
    public let id: UUID
    public let wordID: UUID?
    public let reviewedAt: Date
    public let resultTypeRaw: String
    public let hintLevelUsed: Int
    public let timeTakenSeconds: Double
    public let userResponse: String
    public let stageRaw: String?
    public let attemptNumber: Int?
    public let sessionTypeRaw: String?
    public let eventKey: String?
    public let sessionID: UUID?
    public let senseID: String?
    public let exampleID: String?
    public let exerciseTypeRaw: String?
    public let errorTypeRaw: String?
    public let previousMemoryLevelRaw: String?
    public let newMemoryLevelRaw: String?
    public let previousIntervalDays: Int?
    public let newIntervalDays: Int?
    public let isScheduledReview: Bool?

    public init(
        id: UUID,
        wordID: UUID?,
        reviewedAt: Date,
        resultTypeRaw: String,
        hintLevelUsed: Int,
        timeTakenSeconds: Double,
        userResponse: String,
        stageRaw: String?,
        attemptNumber: Int?,
        sessionTypeRaw: String?,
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
        isScheduledReview: Bool? = nil
    ) {
        self.id = id
        self.wordID = wordID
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
    }
}

public struct AccountPreferencesSnapshot: Codable, Equatable, Sendable {
    public var newWordsPerSessionLimit: Int
    public var preferredPronunciationAccent: String
    public var showIPADuringQuiz: Bool
    public var autoSpeakNewWord: Bool
    public var soundEffectsEnabled: Bool
    public var hapticFeedbackEnabled: Bool
    public var appAppearance: String
    public var dailyWordGoal: Int?
    public var dailyNewWordsLimit: Int?
    public var streakFreezeEnabled: Bool?
    public var streakFreezeTokensRemaining: Int?
    public var streakFreezeUsedDayKeys: [String]?

    public init(
        newWordsPerSessionLimit: Int,
        preferredPronunciationAccent: String,
        showIPADuringQuiz: Bool,
        autoSpeakNewWord: Bool,
        soundEffectsEnabled: Bool,
        hapticFeedbackEnabled: Bool,
        appAppearance: String,
        dailyWordGoal: Int? = DailyGoalAndStreakService.defaultDailyWordGoal,
        dailyNewWordsLimit: Int? = DailyGoalAndStreakService.defaultDailyNewWordsLimit,
        streakFreezeEnabled: Bool? = true,
        streakFreezeTokensRemaining: Int? = DailyGoalAndStreakService.maxFreezeTokens,
        streakFreezeUsedDayKeys: [String]? = []
    ) {
        self.newWordsPerSessionLimit = newWordsPerSessionLimit
        self.preferredPronunciationAccent = preferredPronunciationAccent
        self.showIPADuringQuiz = showIPADuringQuiz
        self.autoSpeakNewWord = autoSpeakNewWord
        self.soundEffectsEnabled = soundEffectsEnabled
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
        self.appAppearance = appAppearance
        self.dailyWordGoal = dailyWordGoal
        self.dailyNewWordsLimit = dailyNewWordsLimit
        self.streakFreezeEnabled = streakFreezeEnabled
        self.streakFreezeTokensRemaining = streakFreezeTokensRemaining
        self.streakFreezeUsedDayKeys = streakFreezeUsedDayKeys
    }

    public static let cleanDefaults = AccountPreferencesSnapshot(
        newWordsPerSessionLimit: 5,
        preferredPronunciationAccent: PronunciationAccent.us.rawValue,
        showIPADuringQuiz: true,
        autoSpeakNewWord: true,
        soundEffectsEnabled: true,
        hapticFeedbackEnabled: true,
        appAppearance: "system",
        dailyWordGoal: DailyGoalAndStreakService.defaultDailyWordGoal,
        dailyNewWordsLimit: DailyGoalAndStreakService.defaultDailyNewWordsLimit,
        streakFreezeEnabled: true,
        streakFreezeTokensRemaining: DailyGoalAndStreakService.maxFreezeTokens,
        streakFreezeUsedDayKeys: []
    )
}

public struct AccountWorkspaceSnapshot: Codable, Equatable, Sendable {
    public var wordProgress: [WordProgressRecordSnapshot]
    public var builtInCollections: [BuiltInCollectionStateSnapshot]
    public var customCollections: [CustomCollectionSnapshot]
    public var customWords: [CustomWordSnapshot]
    public var reviewRecords: [ReviewRecordSnapshot]
    public var activeSessionData: Data?
    public var preferences: AccountPreferencesSnapshot
}

