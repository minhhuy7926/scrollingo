import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(ActivityKit)
import ActivityKit
#endif
#if canImport(AppIntents)
import AppIntents
#endif

// MARK: - V44.0 Legacy Single-Word Widget Payload (Kept for Backward Compatibility)

/// Dữ liệu dùng chung giữa ứng dụng chính Scrollingo và WidgetKit Extension qua App Group `group.com.vocabshield.app`.
public struct ScrollingoSharedWidgetPayload: Codable, Equatable, Sendable {
    public let word: String
    public let ipa: String
    public let vietnameseMeaning: String
    public let exampleSentence: String
    public let streakDays: Int
    public let todayGoalCompleted: Int
    public let dailyWordGoal: Int
    public let isStreakProtected: Bool
    public let updatedAt: Date

    public init(
        word: String,
        ipa: String,
        vietnameseMeaning: String,
        exampleSentence: String,
        streakDays: Int,
        todayGoalCompleted: Int,
        dailyWordGoal: Int,
        isStreakProtected: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.word = word
        self.ipa = ipa
        self.vietnameseMeaning = vietnameseMeaning
        self.exampleSentence = exampleSentence
        self.streakDays = streakDays
        self.todayGoalCompleted = todayGoalCompleted
        self.dailyWordGoal = dailyWordGoal
        self.isStreakProtected = isStreakProtected
        self.updatedAt = updatedAt
    }

    public static let fallback = ScrollingoSharedWidgetPayload(
        word: "resilient",
        ipa: "/rɪˈzɪl·i·ənt/",
        vietnameseMeaning: "kiên cường, bền bỉ",
        exampleSentence: "Stay resilient and practice a little every day.",
        streakDays: 0,
        todayGoalCompleted: 0,
        dailyWordGoal: 5,
        isStreakProtected: false,
        updatedAt: .distantPast
    )
}

// MARK: - V46.0 Rich Multi-Word Home Screen Widget Models & Preferences

/// Trạng thái học tập theo ngày dùng cho dải streak 5 ngày trên Widget.
public struct ScrollingoWidgetDayStatus: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let weekdayLabel: String
    public let isCompleted: Bool
    public let isToday: Bool

    public init(id: String, weekdayLabel: String, isCompleted: Bool, isToday: Bool) {
        self.id = id
        self.weekdayLabel = weekdayLabel
        self.isCompleted = isCompleted
        self.isToday = isToday
    }
}

/// Một thẻ từ vựng gọn nhẹ dùng chung cho Widget Màn hình chính & Màn hình khóa.
public struct ScrollingoWidgetWordItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let word: String
    public let ipa: String
    public let partOfSpeech: String
    public let vietnameseMeaning: String
    public let exampleSentence: String
    public let memoryLevelLabel: String
    public let cefrLevel: String?

    public init(
        id: UUID = UUID(),
        word: String,
        ipa: String,
        partOfSpeech: String = "",
        vietnameseMeaning: String,
        exampleSentence: String = "",
        memoryLevelLabel: String = "Mới",
        cefrLevel: String? = nil
    ) {
        self.id = id
        self.word = word
        self.ipa = ipa
        self.partOfSpeech = partOfSpeech
        self.vietnameseMeaning = vietnameseMeaning
        self.exampleSentence = exampleSentence
        self.memoryLevelLabel = memoryLevelLabel
        self.cefrLevel = cefrLevel
    }

    /// Chuẩn hóa nhãn từ loại ngắn gọn tiếng Việt để hiển thị tinh tế trên Widget.
    public var cleanPartOfSpeechLabel: String {
        let trimmed = partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        switch trimmed.lowercased() {
        case "noun", "n", "n.": return "Danh từ"
        case "verb", "v", "v.": return "Động từ"
        case "adjective", "adj", "adj.": return "Tính từ"
        case "adverb", "adv", "adv.": return "Trạng từ"
        case "preposition", "prep", "prep.": return "Giới từ"
        case "conjunction", "conj", "conj.": return "Liên từ"
        case "pronoun", "pron", "pron.": return "Đại từ"
        case "phrase", "idiom": return "Cụm từ"
        default: return trimmed
        }
    }

    /// Nhãn metadata gọn nhất (ví dụ `"B2 · Động từ"`, `"B2"`, hoặc `"Động từ"`).
    public var cleanMetaBadge: String? {
        let cefr = cefrLevel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pos = cleanPartOfSpeechLabel
        if !cefr.isEmpty && !pos.isEmpty {
            return "\(cefr) · \(pos)"
        }
        if !cefr.isEmpty {
            return cefr
        }
        if !pos.isEmpty {
            return pos
        }
        return nil
    }

    public static let fallback = ScrollingoWidgetWordItem(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID(),
        word: ScrollingoSharedWidgetPayload.fallback.word,
        ipa: ScrollingoSharedWidgetPayload.fallback.ipa,
        partOfSpeech: "adjective",
        vietnameseMeaning: ScrollingoSharedWidgetPayload.fallback.vietnameseMeaning,
        exampleSentence: ScrollingoSharedWidgetPayload.fallback.exampleSentence,
        memoryLevelLabel: "Mới",
        cefrLevel: "B2"
    )
}

/// Chế độ hiển thị nội dung trên Widget Màn hình chính.
public enum ScrollingoWidgetDisplayMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard
    case flashcard

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .standard: return "Đầy đủ nghĩa"
        case .flashcard: return "Flashcard tự nhớ"
        }
    }

    public var subtitle: String {
        switch self {
        case .standard: return "Luôn hiển thị nghĩa tiếng Việt và ví dụ"
        case .flashcard: return "Ẩn nghĩa cho tới khi bạn bấm chạm lật thẻ"
        }
    }
}

/// Nguồn chọn bộ từ hiển thị ngoài Màn hình chính.
public enum ScrollingoWidgetWordSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case smartReview
    case dueOnly
    case allLibrary

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .smartReview: return "Ưu tiên từ cần ôn"
        case .dueOnly: return "Chỉ từ đến hạn"
        case .allLibrary: return "Tất cả thư viện"
        }
    }
}

/// Tần suất tự động xoay vòng sang từ vựng tiếp theo trên Timeline Widget.
public enum ScrollingoWidgetRefreshInterval: Int, Codable, CaseIterable, Identifiable, Sendable {
    case every30Minutes = 30
    case everyHour = 60
    case every3Hours = 180
    case daily = 1440

    public var id: Int { rawValue }

    public var displayTitle: String {
        switch self {
        case .every30Minutes: return "Mỗi 30 phút"
        case .everyHour: return "Mỗi 1 giờ"
        case .every3Hours: return "Mỗi 3 giờ"
        case .daily: return "Mỗi ngày"
        }
    }
}

/// Cấu hình Widget do người dùng tùy chỉnh trong Cài đặt & đọc bởi Extension.
public struct ScrollingoWidgetPreferences: Codable, Equatable, Sendable {
    public var displayMode: ScrollingoWidgetDisplayMode
    public var wordSource: ScrollingoWidgetWordSource
    public var refreshInterval: ScrollingoWidgetRefreshInterval

    public init(
        displayMode: ScrollingoWidgetDisplayMode = .standard,
        wordSource: ScrollingoWidgetWordSource = .smartReview,
        refreshInterval: ScrollingoWidgetRefreshInterval = .everyHour
    ) {
        self.displayMode = displayMode
        self.wordSource = wordSource
        self.refreshInterval = refreshInterval
    }

    public static let `default` = ScrollingoWidgetPreferences()
}

/// Snapshot toàn diện cho cả Widget Từ vựng & Widget Chuỗi học/Mục tiêu.
public struct ScrollingoWidgetDeckSnapshot: Codable, Equatable, Sendable {
    public var words: [ScrollingoWidgetWordItem]
    public var currentIndex: Int
    public var isMeaningRevealed: Bool
    public var preferences: ScrollingoWidgetPreferences
    public var streakDays: Int
    public var isStreakProtected: Bool
    public var freezeTokensRemaining: Int
    public var todayGoalCompleted: Int
    public var dailyWordGoal: Int
    public var newCount: Int
    public var familiarCount: Int
    public var solidCount: Int
    public var masteredCount: Int
    public var dueReviewCount: Int
    public var libraryWordsCount: Int
    public var activeStudyDayKeys: [String]
    public var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case words
        case currentIndex
        case isMeaningRevealed
        case preferences
        case streakDays
        case isStreakProtected
        case freezeTokensRemaining
        case todayGoalCompleted
        case dailyWordGoal
        case newCount
        case familiarCount
        case solidCount
        case masteredCount
        case dueReviewCount
        case libraryWordsCount
        case activeStudyDayKeys
        case updatedAt
    }

    public init(
        words: [ScrollingoWidgetWordItem],
        currentIndex: Int = 0,
        isMeaningRevealed: Bool = false,
        preferences: ScrollingoWidgetPreferences = .default,
        streakDays: Int = 0,
        isStreakProtected: Bool = false,
        freezeTokensRemaining: Int = 2,
        todayGoalCompleted: Int = 0,
        dailyWordGoal: Int = 5,
        newCount: Int = 0,
        familiarCount: Int = 0,
        solidCount: Int = 0,
        masteredCount: Int = 0,
        dueReviewCount: Int = 0,
        libraryWordsCount: Int = 0,
        updatedAt: Date = Date(),
        activeStudyDayKeys: [String] = []
    ) {
        self.words = words
        self.currentIndex = currentIndex
        self.isMeaningRevealed = isMeaningRevealed
        self.preferences = preferences
        self.streakDays = streakDays
        self.isStreakProtected = isStreakProtected
        self.freezeTokensRemaining = freezeTokensRemaining
        self.todayGoalCompleted = todayGoalCompleted
        self.dailyWordGoal = dailyWordGoal
        self.newCount = newCount
        self.familiarCount = familiarCount
        self.solidCount = solidCount
        self.masteredCount = masteredCount
        self.dueReviewCount = dueReviewCount
        self.libraryWordsCount = libraryWordsCount
        self.activeStudyDayKeys = activeStudyDayKeys
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.words = try container.decodeIfPresent([ScrollingoWidgetWordItem].self, forKey: .words) ?? Self.fallbackWords
        self.currentIndex = try container.decodeIfPresent(Int.self, forKey: .currentIndex) ?? 0
        self.isMeaningRevealed = try container.decodeIfPresent(Bool.self, forKey: .isMeaningRevealed) ?? false
        self.preferences = try container.decodeIfPresent(ScrollingoWidgetPreferences.self, forKey: .preferences) ?? .default
        self.streakDays = try container.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0
        self.isStreakProtected = try container.decodeIfPresent(Bool.self, forKey: .isStreakProtected) ?? false
        self.freezeTokensRemaining = try container.decodeIfPresent(Int.self, forKey: .freezeTokensRemaining) ?? 2
        self.todayGoalCompleted = try container.decodeIfPresent(Int.self, forKey: .todayGoalCompleted) ?? 0
        self.dailyWordGoal = try container.decodeIfPresent(Int.self, forKey: .dailyWordGoal) ?? 5
        self.newCount = try container.decodeIfPresent(Int.self, forKey: .newCount) ?? 0
        self.familiarCount = try container.decodeIfPresent(Int.self, forKey: .familiarCount) ?? 0
        self.solidCount = try container.decodeIfPresent(Int.self, forKey: .solidCount) ?? 0
        self.masteredCount = try container.decodeIfPresent(Int.self, forKey: .masteredCount) ?? 0
        self.dueReviewCount = try container.decodeIfPresent(Int.self, forKey: .dueReviewCount) ?? 0
        self.libraryWordsCount = try container.decodeIfPresent(Int.self, forKey: .libraryWordsCount) ?? 0
        self.activeStudyDayKeys = try container.decodeIfPresent([String].self, forKey: .activeStudyDayKeys) ?? []
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(words, forKey: .words)
        try container.encode(currentIndex, forKey: .currentIndex)
        try container.encode(isMeaningRevealed, forKey: .isMeaningRevealed)
        try container.encode(preferences, forKey: .preferences)
        try container.encode(streakDays, forKey: .streakDays)
        try container.encode(isStreakProtected, forKey: .isStreakProtected)
        try container.encode(freezeTokensRemaining, forKey: .freezeTokensRemaining)
        try container.encode(todayGoalCompleted, forKey: .todayGoalCompleted)
        try container.encode(dailyWordGoal, forKey: .dailyWordGoal)
        try container.encode(newCount, forKey: .newCount)
        try container.encode(familiarCount, forKey: .familiarCount)
        try container.encode(solidCount, forKey: .solidCount)
        try container.encode(masteredCount, forKey: .masteredCount)
        try container.encode(dueReviewCount, forKey: .dueReviewCount)
        try container.encode(libraryWordsCount, forKey: .libraryWordsCount)
        try container.encode(activeStudyDayKeys, forKey: .activeStudyDayKeys)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    public var activeWord: ScrollingoWidgetWordItem {
        guard !words.isEmpty else { return .fallback }
        let count = words.count
        let normalized = ((currentIndex % count) + count) % count
        return words[normalized]
    }

    public func upcomingWords(limit: Int = 2) -> [ScrollingoWidgetWordItem] {
        guard words.count > 1, limit > 0 else { return [] }
        let count = words.count
        let capped = min(limit, count - 1)
        return (1...capped).map { offset in
            let idx = (((currentIndex + offset) % count) + count) % count
            return words[idx]
        }
    }

    public var wordDeepLinkURL: URL {
        let active = activeWord
        let encodedTerm = active.word.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? active.word
        return URL(string: "scrollingo://word/\(active.id.uuidString)?term=\(encodedTerm)")
            ?? URL(string: "scrollingo://home")!
    }

    public func rotatedSnapshot(by offset: Int, updatedAt: Date = Date()) -> ScrollingoWidgetDeckSnapshot {
        var copy = self
        guard !words.isEmpty else { return copy }
        let count = words.count
        copy.currentIndex = (((currentIndex + offset) % count) + count) % count
        copy.isMeaningRevealed = false
        copy.updatedAt = updatedAt
        return copy
    }

    /// Tự động tiến sang từ mới tương ứng mỗi khi trôi qua 1 chu kỳ (mặc định 60 phút), giữ nguyên mốc giờ nếu chưa hết chu kỳ.
    public func resolvedSnapshot(at now: Date = Date()) -> ScrollingoWidgetDeckSnapshot {
        guard !words.isEmpty else { return self }
        let stepSeconds = TimeInterval(max(15, preferences.refreshInterval.rawValue) * 60)

        if updatedAt == .distantPast {
            let slotIndex = Int(floor(now.timeIntervalSinceReferenceDate / stepSeconds))
            let slotStart = Date(timeIntervalSinceReferenceDate: Double(slotIndex) * stepSeconds)
            return rotatedSnapshot(by: slotIndex, updatedAt: slotStart)
        }

        guard now > updatedAt else { return self }
        let elapsedSteps = Int(floor(now.timeIntervalSince(updatedAt) / stepSeconds))
        guard elapsedSteps > 0 else { return self }
        let newAnchor = updatedAt.addingTimeInterval(Double(elapsedSteps) * stepSeconds)
        return rotatedSnapshot(by: elapsedSteps, updatedAt: newAnchor)
    }

    /// Trả về trạng thái N ngày gần nhất tính đến hôm nay (mặc định 5 ngày, ví dụ `T7 CN T2 T3 T4`).
    public func trailingWeekdays(
        count: Int = 5,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [ScrollingoWidgetDayStatus] {
        let safeCount = max(1, count)
        let todayStart = calendar.startOfDay(for: now)
        let keySet = Set(activeStudyDayKeys)
        let hasExplicitKeys = !keySet.isEmpty

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"

        return (-(safeCount - 1)...0).map { offset in
            let dayDate = calendar.date(byAdding: .day, value: offset, to: todayStart) ?? todayStart
            let key = formatter.string(from: dayDate)
            let isToday = (offset == 0)
            let weekdayNumber = calendar.component(.weekday, from: dayDate)
            let label: String
            switch weekdayNumber {
            case 1: label = "CN"
            case 2: label = "T2"
            case 3: label = "T3"
            case 4: label = "T4"
            case 5: label = "T5"
            case 6: label = "T6"
            case 7: label = "T7"
            default: label = ""
            }

            let isCompleted: Bool
            if hasExplicitKeys {
                isCompleted = keySet.contains(key) || (isToday && todayGoalCompleted > 0)
            } else if streakDays > 0 {
                if todayGoalCompleted > 0 {
                    isCompleted = offset > -streakDays
                } else {
                    isCompleted = offset < 0 && offset >= -streakDays
                }
            } else {
                isCompleted = isToday && todayGoalCompleted > 0
            }

            return ScrollingoWidgetDayStatus(
                id: key,
                weekdayLabel: label,
                isCompleted: isCompleted,
                isToday: isToday
            )
        }
    }

    public static let fallbackWords: [ScrollingoWidgetWordItem] = [
        .fallback,
        ScrollingoWidgetWordItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002") ?? UUID(),
            word: "serendipity",
            ipa: "/ˌser·ənˈdɪp·ə·ti/",
            partOfSpeech: "noun",
            vietnameseMeaning: "sự tình cờ may mắn",
            exampleSentence: "Finding a great book was pure serendipity.",
            memoryLevelLabel: "Làm quen",
            cefrLevel: "C1"
        ),
        ScrollingoWidgetWordItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000003") ?? UUID(),
            word: "momentum",
            ipa: "/məˈmen·təm/",
            partOfSpeech: "noun",
            vietnameseMeaning: "đà tiến triển, động lực",
            exampleSentence: "Keep your daily learning momentum going.",
            memoryLevelLabel: "Nhớ vững",
            cefrLevel: "B2"
        )
    ]

    public static let fallback = ScrollingoWidgetDeckSnapshot(
        words: fallbackWords,
        currentIndex: 0,
        isMeaningRevealed: false,
        preferences: .default,
        streakDays: 0,
        isStreakProtected: false,
        freezeTokensRemaining: 2,
        todayGoalCompleted: 0,
        dailyWordGoal: 5,
        newCount: 20,
        familiarCount: 0,
        solidCount: 0,
        masteredCount: 0,
        dueReviewCount: 0,
        libraryWordsCount: 20,
        updatedAt: .distantPast
    )
}

// MARK: - Deep Link Router

public enum ScrollingoDeepLinkRoute: Equatable, Sendable {
    case home
    case limits
    case settings
    case widgetSetup
    case study
    case quickAudio
    case challenge
    case word(id: UUID?, term: String?)
}

public enum ScrollingoDeepLinkRouter {
    public static func parse(_ url: URL) -> ScrollingoDeepLinkRoute? {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "scrollingo" || scheme == "vocabshield" else {
            return nil
        }

        let host = (url.host ?? "").lowercased()
        let pathParts = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let queryTerm = components?.queryItems?.first(where: { $0.name == "term" })?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        switch host {
        case "", "home":
            return .home
        case "limits", "shield":
            return .limits
        case "settings":
            return .settings
        case "widget-setup", "widget", "widgets":
            return .widgetSetup
        case "study", "learn":
            return .study
        case "quick-audio", "quickreview", "audio":
            return .quickAudio
        case "challenge", "quiz":
            return .challenge
        case "word":
            let rawFirst = pathParts.first?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let rawFirst, let parsedID = UUID(uuidString: rawFirst) {
                let fallbackTerm = (queryTerm?.isEmpty == false) ? queryTerm : nil
                return .word(id: parsedID, term: fallbackTerm)
            }
            let term = (rawFirst?.isEmpty == false ? rawFirst : nil) ?? (queryTerm?.isEmpty == false ? queryTerm : nil)
            return .word(id: nil, term: term)
        default:
            return .home
        }
    }
}

// MARK: - App Group Shared Widget Store

/// Kho lưu trữ JSON đồng bộ cho WidgetKit qua App Group `group.com.vocabshield.app`.
public final class ScrollingoSharedWidgetStore: @unchecked Sendable {
    public static let shared = ScrollingoSharedWidgetStore()
    public static let appGroupID = "group.com.vocabshield.app"
    public static let payloadKey = "scrollingo_widget_word_of_day_v1"
    public static let deckSnapshotKey = "scrollingo_widget_deck_snapshot_v2"
    public static let preferencesKey = "scrollingo_widget_preferences_v2"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = nil) {
        if let defaults {
            self.defaults = defaults
        } else {
            self.defaults = UserDefaults(suiteName: Self.appGroupID) ?? .standard
        }
    }

    public func savePayload(
        _ payload: ScrollingoSharedWidgetPayload,
        reloadTimelines: Bool = true
    ) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        defaults.set(data, forKey: Self.payloadKey)
        if reloadTimelines {
            reloadWidgetTimelinesIfLive()
        }
    }

    public func loadPayload() -> ScrollingoSharedWidgetPayload {
        guard let data = defaults.data(forKey: Self.payloadKey),
              let decoded = try? JSONDecoder().decode(ScrollingoSharedWidgetPayload.self, from: data) else {
            return .fallback
        }
        return decoded
    }

    public func loadPreferences() -> ScrollingoWidgetPreferences {
        guard let data = defaults.data(forKey: Self.preferencesKey),
              let decoded = try? JSONDecoder().decode(ScrollingoWidgetPreferences.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func savePreferences(
        _ preferences: ScrollingoWidgetPreferences,
        reloadTimelines: Bool = true
    ) {
        if let data = try? JSONEncoder().encode(preferences) {
            defaults.set(data, forKey: Self.preferencesKey)
        }
        if defaults.data(forKey: Self.deckSnapshotKey) != nil {
            var current = loadDeckSnapshot()
            current.preferences = preferences
            current.isMeaningRevealed = false
            saveDeckSnapshot(current, reloadTimelines: reloadTimelines)
        } else if reloadTimelines {
            reloadWidgetTimelinesIfLive()
        }
    }

    public func saveDeckSnapshot(
        _ snapshot: ScrollingoWidgetDeckSnapshot,
        reloadTimelines: Bool = true
    ) {
        var sanitized = snapshot
        if !sanitized.words.isEmpty {
            let count = sanitized.words.count
            sanitized.currentIndex = ((sanitized.currentIndex % count) + count) % count
        } else {
            sanitized.currentIndex = 0
        }

        if let data = try? JSONEncoder().encode(sanitized) {
            defaults.set(data, forKey: Self.deckSnapshotKey)
        }

        let active = sanitized.activeWord
        let legacyPayload = ScrollingoSharedWidgetPayload(
            word: active.word,
            ipa: active.ipa,
            vietnameseMeaning: active.vietnameseMeaning,
            exampleSentence: active.exampleSentence,
            streakDays: sanitized.streakDays,
            todayGoalCompleted: sanitized.todayGoalCompleted,
            dailyWordGoal: sanitized.dailyWordGoal,
            isStreakProtected: sanitized.isStreakProtected,
            updatedAt: sanitized.updatedAt
        )
        savePayload(legacyPayload, reloadTimelines: reloadTimelines)
    }

    public func loadDeckSnapshot() -> ScrollingoWidgetDeckSnapshot {
        let savedPrefs = loadPreferences()
        if let data = defaults.data(forKey: Self.deckSnapshotKey),
           var decoded = try? JSONDecoder().decode(ScrollingoWidgetDeckSnapshot.self, from: data) {
            decoded.preferences = savedPrefs
            if decoded.words.isEmpty {
                decoded.words = ScrollingoWidgetDeckSnapshot.fallbackWords
                decoded.currentIndex = 0
            }
            return decoded
        }

        let legacy = loadPayload()
        let words: [ScrollingoWidgetWordItem]
        if legacy.word == ScrollingoSharedWidgetPayload.fallback.word && legacy.updatedAt == .distantPast {
            words = ScrollingoWidgetDeckSnapshot.fallbackWords
        } else {
            words = [
                ScrollingoWidgetWordItem(
                    word: legacy.word,
                    ipa: legacy.ipa,
                    vietnameseMeaning: legacy.vietnameseMeaning,
                    exampleSentence: legacy.exampleSentence
                )
            ]
        }

        return ScrollingoWidgetDeckSnapshot(
            words: words,
            currentIndex: 0,
            isMeaningRevealed: false,
            preferences: savedPrefs,
            streakDays: legacy.streakDays,
            isStreakProtected: legacy.isStreakProtected,
            todayGoalCompleted: legacy.todayGoalCompleted,
            dailyWordGoal: legacy.dailyWordGoal,
            updatedAt: legacy.updatedAt
        )
    }

    @discardableResult
    public func advanceWord(
        by step: Int = 1,
        reloadTimelines: Bool = true
    ) -> ScrollingoWidgetDeckSnapshot {
        let now = Date()
        let current = loadDeckSnapshot().resolvedSnapshot(at: now)
        let next = current.rotatedSnapshot(by: step, updatedAt: now)
        saveDeckSnapshot(next, reloadTimelines: reloadTimelines)
        return next
    }

    @discardableResult
    public func toggleMeaningVisibility(reloadTimelines: Bool = true) -> ScrollingoWidgetDeckSnapshot {
        let now = Date()
        var current = loadDeckSnapshot().resolvedSnapshot(at: now)
        current.isMeaningRevealed.toggle()
        saveDeckSnapshot(current, reloadTimelines: reloadTimelines)
        return current
    }

    public static func buildTimelineEntries(
        from snapshot: ScrollingoWidgetDeckSnapshot,
        now: Date = Date(),
        maxEntries: Int = 8,
        cycleFullHorizon: Bool = false
    ) -> [(date: Date, snapshot: ScrollingoWidgetDeckSnapshot)] {
        let wordCount = max(1, snapshot.words.count)
        let stepMinutes = max(15, snapshot.preferences.refreshInterval.rawValue)

        guard cycleFullHorizon else {
            let entryCount = max(1, min(maxEntries, wordCount))
            return (0..<entryCount).map { offset in
                let entryDate = Calendar.current.date(byAdding: .minute, value: offset * stepMinutes, to: now)
                    ?? now.addingTimeInterval(TimeInterval(offset * stepMinutes * 60))
                if offset == 0 {
                    return (entryDate, snapshot)
                } else {
                    return (entryDate, snapshot.rotatedSnapshot(by: offset, updatedAt: entryDate))
                }
            }
        }

        let base = snapshot.resolvedSnapshot(at: now)
        let entryCount = max(1, maxEntries)
        let stepSeconds = TimeInterval(stepMinutes * 60)

        let firstNextBoundary: Date
        if base.updatedAt != .distantPast,
           now >= base.updatedAt,
           now.timeIntervalSince(base.updatedAt) < stepSeconds {
            firstNextBoundary = base.updatedAt.addingTimeInterval(stepSeconds)
        } else {
            firstNextBoundary = now.addingTimeInterval(stepSeconds)
        }

        return (0..<entryCount).map { offset in
            if offset == 0 {
                return (now, base)
            }
            let entryDate = firstNextBoundary.addingTimeInterval(Double(offset - 1) * stepSeconds)
            return (entryDate, base.rotatedSnapshot(by: offset, updatedAt: entryDate))
        }
    }

    private func reloadWidgetTimelinesIfLive() {
        #if canImport(WidgetKit)
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            WidgetCenter.shared.reloadAllTimelines()
        }
        #endif
    }
}

// MARK: - iOS 17+ Interactive Widget App Intents

#if canImport(AppIntents)
@available(iOS 17.0, *)
public struct ScrollingoNextWidgetWordIntent: AppIntent {
    public static let title: LocalizedStringResource = "Từ vựng tiếp theo"
    public static let description = IntentDescription("Chuyển sang từ vựng tiếp theo trên widget Scrollingo.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = ScrollingoSharedWidgetStore.shared.advanceWord(by: 1, reloadTimelines: true)
        return .result()
    }
}

@available(iOS 17.0, *)
public struct ScrollingoPreviousWidgetWordIntent: AppIntent {
    public static let title: LocalizedStringResource = "Từ vựng trước đó"
    public static let description = IntentDescription("Quay lại từ vựng trước trên widget Scrollingo.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = ScrollingoSharedWidgetStore.shared.advanceWord(by: -1, reloadTimelines: true)
        return .result()
    }
}

@available(iOS 17.0, *)
public struct ScrollingoToggleWidgetMeaningIntent: AppIntent {
    public static let title: LocalizedStringResource = "Hiện hoặc ẩn nghĩa"
    public static let description = IntentDescription("Lật xem nghĩa tiếng Việt ngay trên thẻ widget flashcard.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = ScrollingoSharedWidgetStore.shared.toggleMeaningVisibility(reloadTimelines: true)
        return .result()
    }
}

@available(iOS 17.0, *)
public enum ScrollingoWidgetModeAppOption: String, AppEnum, Sendable {
    case standard
    case flashcard

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Chế độ hiển thị"
    public static let caseDisplayRepresentations: [ScrollingoWidgetModeAppOption: DisplayRepresentation] = [
        .standard: "Hiện nghĩa ngay",
        .flashcard: "Flashcard tự nhớ (chạm lật nghĩa)"
    ]
}

@available(iOS 17.0, *)
public enum ScrollingoWidgetIntervalAppOption: Int, AppEnum, Sendable {
    case every30Minutes = 30
    case everyHour = 60
    case every3Hours = 180
    case daily = 1440

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Đổi từ tự động"
    public static let caseDisplayRepresentations: [ScrollingoWidgetIntervalAppOption: DisplayRepresentation] = [
        .every30Minutes: "Mỗi 30 phút",
        .everyHour: "Mỗi 1 giờ",
        .every3Hours: "Mỗi 3 giờ",
        .daily: "Mỗi ngày"
    ]
}

@available(iOS 17.0, *)
public struct ScrollingoWordWidgetConfigurationIntent: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Tùy chỉnh tiện ích từ vựng"
    public static let description = IntentDescription("Chọn cách hiển thị nghĩa và tốc độ đổi từ ngoài Màn hình chính.")

    @Parameter(title: "Chế độ hiển thị", default: .standard)
    public var displayMode: ScrollingoWidgetModeAppOption

    @Parameter(title: "Đổi từ tự động", default: .everyHour)
    public var refreshInterval: ScrollingoWidgetIntervalAppOption

    public init() {}
}
#endif

// MARK: - V44.0 Live Activity / Dynamic Island

#if canImport(ActivityKit)
/// Thuộc tính Live Activity / Dynamic Island hiển thị thời gian thưởng còn lại sau khi mở khóa bằng Quiz từ vựng.
@available(iOS 16.1, *)
public struct ScrollingoUnlockActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var remainingMinutes: Int
        public var expiresAt: Date
        public var isExpired: Bool

        public init(remainingMinutes: Int, expiresAt: Date, isExpired: Bool) {
            self.remainingMinutes = remainingMinutes
            self.expiresAt = expiresAt
            self.isExpired = isExpired
        }
    }

    public var appDisplayName: String
    public var grantedMinutes: Int
    public var startedAt: Date

    public init(appDisplayName: String, grantedMinutes: Int, startedAt: Date) {
        self.appDisplayName = appDisplayName
        self.grantedMinutes = grantedMinutes
        self.startedAt = startedAt
    }
}

/// Quản lý vòng đời Live Activity trên Lock Screen & Dynamic Island khi người dùng mở khóa ứng dụng giải trí.
public enum ScrollingoUnlockLiveActivityManager {
    public static func startOrUpdate(
        appDisplayName: String,
        durationSeconds: Int,
        expiresAt: Date
    ) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        guard #available(iOS 16.2, *) else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let grantedMinutes = max(1, Int(ceil(Double(durationSeconds) / 60.0)))
        let cleanAppName = appDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Ứng dụng giải trí"
            : appDisplayName
        let startedAt = Date()
        let attributes = ScrollingoUnlockActivityAttributes(
            appDisplayName: cleanAppName,
            grantedMinutes: grantedMinutes,
            startedAt: startedAt
        )
        let state = ScrollingoUnlockActivityAttributes.ContentState(
            remainingMinutes: grantedMinutes,
            expiresAt: expiresAt,
            isExpired: false
        )

        Task {
            for existing in Activity<ScrollingoUnlockActivityAttributes>.activities {
                await existing.end(nil, dismissalPolicy: .immediate)
            }
            let content = ActivityContent(state: state, staleDate: expiresAt)
            _ = try? Activity<ScrollingoUnlockActivityAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
        }
    }

    public static func endAll() {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        guard #available(iOS 16.2, *) else { return }

        Task {
            for existing in Activity<ScrollingoUnlockActivityAttributes>.activities {
                await existing.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
#endif
