import Foundation
import SwiftData
import UserNotifications

/// Ảnh chụp giá trị thuần (`Sendable`) của `NotificationPreference` để tránh đọc SwiftData `@Model` ngoài `@MainActor`.
public struct NotificationPreferenceSnapshot: Sendable, Equatable {
    public let isEnabled: Bool
    public let morningEnabled: Bool
    public let morningTimeHour: Int
    public let morningTimeMinute: Int
    public let middayEnabled: Bool
    public let middayTimeHour: Int
    public let middayTimeMinute: Int
    public let nightEnabled: Bool
    public let nightTimeHour: Int
    public let nightTimeMinute: Int
    public let wordsPerNotification: Int
    public let soundEnabled: Bool
    public let prioritizeDueWords: Bool

    public init(
        isEnabled: Bool = true,
        morningEnabled: Bool = true,
        morningTimeHour: Int = 7,
        morningTimeMinute: Int = 30,
        middayEnabled: Bool = true,
        middayTimeHour: Int = 12,
        middayTimeMinute: Int = 15,
        nightEnabled: Bool = true,
        nightTimeHour: Int = 22,
        nightTimeMinute: Int = 30,
        wordsPerNotification: Int = 1,
        soundEnabled: Bool = true,
        prioritizeDueWords: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.morningEnabled = morningEnabled
        self.morningTimeHour = min(23, max(0, morningTimeHour))
        self.morningTimeMinute = min(59, max(0, morningTimeMinute))
        self.middayEnabled = middayEnabled
        self.middayTimeHour = min(23, max(0, middayTimeHour))
        self.middayTimeMinute = min(59, max(0, middayTimeMinute))
        self.nightEnabled = nightEnabled
        self.nightTimeHour = min(23, max(0, nightTimeHour))
        self.nightTimeMinute = min(59, max(0, nightTimeMinute))
        self.wordsPerNotification = min(3, max(1, wordsPerNotification))
        self.soundEnabled = soundEnabled
        self.prioritizeDueWords = prioritizeDueWords
    }

    public init(from preference: NotificationPreference) {
        self.init(
            isEnabled: preference.isEnabled,
            morningEnabled: preference.morningEnabled,
            morningTimeHour: preference.morningTimeHour,
            morningTimeMinute: preference.morningTimeMinute,
            middayEnabled: preference.middayEnabled,
            middayTimeHour: preference.middayTimeHour,
            middayTimeMinute: preference.middayTimeMinute,
            nightEnabled: preference.nightEnabled,
            nightTimeHour: preference.nightTimeHour,
            nightTimeMinute: preference.nightTimeMinute,
            wordsPerNotification: preference.wordsPerNotification,
            soundEnabled: preference.soundEnabled,
            prioritizeDueWords: preference.prioritizeDueWords
        )
    }
}

/// Ảnh chụp giá trị thuần (`Sendable`) của `VocabularyWord` dùng cho lập lịch thông báo nền an toàn đa luồng.
public struct NotificationWordSnapshot: Sendable, Equatable {
    public let id: UUID
    public let word: String
    public let ipa: String
    public let vietnameseMeaning: String
    public let exampleSentence: String
    public let memoryLevel: WordMemoryLevel
    public let nextReviewAt: Date

    public init(
        id: UUID = UUID(),
        word: String,
        ipa: String,
        vietnameseMeaning: String,
        exampleSentence: String = "",
        memoryLevel: WordMemoryLevel = .newWord,
        nextReviewAt: Date = Date()
    ) {
        self.id = id
        self.word = word
        self.ipa = ipa
        self.vietnameseMeaning = vietnameseMeaning
        self.exampleSentence = exampleSentence
        self.memoryLevel = memoryLevel
        self.nextReviewAt = nextReviewAt
    }

    public init(from model: VocabularyWord) {
        self.init(
            id: model.id,
            word: model.word,
            ipa: model.ipa,
            vietnameseMeaning: model.vietnameseMeaning,
            exampleSentence: model.exampleSentence,
            memoryLevel: model.memoryLevel,
            nextReviewAt: model.nextReviewAt
        )
    }
}

/// Protocol trừu tượng hoá việc lập lịch thông báo để dễ dàng test và mock
public protocol NotificationScheduling: Sendable {
    func requestAuthorization() async -> Bool
    func checkAuthorizationStatus() async -> UNAuthorizationStatus
    func scheduleDailyNotifications(preference: NotificationPreference, words: [VocabularyWord]) async -> Int
    func cancelAllScheduledNotifications()
}

/// Bộ điều phối thông báo học từ vựng thụ động (Passive Learning Notifications)
public final class NotificationScheduler: NotificationScheduling, @unchecked Sendable {
    public static let shared = NotificationScheduler()

    private let center: UNUserNotificationCenter

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    /// Yêu cầu cấp quyền gửi thông báo từ người dùng
    public func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            print("Failed to request notification auth: \(error)")
            return false
        }
    }

    /// Kiểm tra trạng thái cấp quyền hiện tại
    public func checkAuthorizationStatus() async -> UNAuthorizationStatus {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus
    }

    public static let studyThreadIdentifier = "scrollingo.study"
    public static let screenTimeThreadIdentifier = "scrollingo.screentime"
    public static let studyCategoryIdentifier = "scrollingo.study.reminder"
    public static let screenTimeCategoryIdentifier = "scrollingo.screentime.alert"
    public static let previewNotificationIdentifier = "scrollingo.notification.preview"

    // Action identifiers trên thông báo học tập (KHÔNG BAO GIỜ tự nâng bậc SRS hay ghi ReviewRecord).
    public static let studyActionReviewNowIdentifier = "scrollingo.study.action.reviewNow"
    public static let studyActionSnoozeTonightIdentifier = "scrollingo.study.action.snoozeTonight"
    public static let studyActionQuick30sIdentifier = "scrollingo.study.action.quick30s"
    public static let legacyActionRememberedIdentifier = "scrollingo.study.action.remembered"

    /// Đăng ký lại notification categories với hệ thống để `usernoted` đồng bộ metadata & các nút hành động an toàn.
    public func registerNotificationCategories() {
        let reviewNowAction = UNNotificationAction(
            identifier: Self.studyActionReviewNowIdentifier,
            title: "Ôn ngay",
            options: [.foreground]
        )
        let snoozeTonightAction = UNNotificationAction(
            identifier: Self.studyActionSnoozeTonightIdentifier,
            title: "Nhắc lại tối nay",
            options: []
        )
        let quick30sAction = UNNotificationAction(
            identifier: Self.studyActionQuick30sIdentifier,
            title: "Luyện 30 giây",
            options: [.foreground]
        )

        let studyCategory = UNNotificationCategory(
            identifier: Self.studyCategoryIdentifier,
            actions: [reviewNowAction, snoozeTonightAction, quick30sAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        let screenTimeCategory = UNNotificationCategory(
            identifier: Self.screenTimeCategoryIdentifier,
            actions: [],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([studyCategory, screenTimeCategory])
    }

    /// Lên lịch nhắc lại vào 20:30 tối nay (hoặc +2 giờ nếu đã gần/qua 20:30). Chỉ ghi UNUserNotificationCenter, KHÔNG chạm SwiftData/SRS.
    public func scheduleTonightSnoozeReminder(
        from sourceContent: UNNotificationContent,
        now: Date = Date(),
        calendar: Calendar = .current
    ) async {
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = 20
        components.minute = 30
        components.second = 0
        let plannedTonight = calendar.date(from: components) ?? now.addingTimeInterval(7200)
        let fireDate = plannedTonight > now.addingTimeInterval(900)
            ? plannedTonight
            : now.addingTimeInterval(7200)
        let interval = max(60, fireDate.timeIntervalSince(now))

        let mutable = UNMutableNotificationContent()
        mutable.title = sourceContent.title.isEmpty ? "Scrollingo • Nhắc ôn tối nay" : sourceContent.title
        mutable.subtitle = sourceContent.subtitle
        mutable.body = sourceContent.body
        mutable.sound = .default
        mutable.categoryIdentifier = Self.studyCategoryIdentifier
        mutable.threadIdentifier = Self.studyThreadIdentifier
        mutable.userInfo = sourceContent.userInfo

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let id = "scrollingo.study.snooze.\(UUID().uuidString)"
        let request = UNNotificationRequest(identifier: id, content: mutable, trigger: trigger)
        try? await center.add(request)
    }

    /// Định dạng nội dung thông báo chuẩn đồng nhất:
    /// - 1 từ: Title `"Scrollingo • Nhắc từ mới"` / `"Scrollingo • Ôn từ vựng"`, Subtitle `"word  /ipa/"`, Body `"Nghĩa\nVD: ..."`
    /// - 2–3 từ (theo cài đặt `wordsPerNotification`): gom ngắn gọn danh sách từ và nghĩa trong cùng 1 thông báo.
    public static func formatPayload(word: VocabularyWord) -> (title: String, subtitle: String, body: String) {
        formatPayload(wordSnapshot: NotificationWordSnapshot(from: word))
    }

    public static func formatPayload(wordSnapshot: NotificationWordSnapshot) -> (title: String, subtitle: String, body: String) {
        let category = (wordSnapshot.memoryLevel == .newWord) ? "Nhắc từ mới" : "Ôn từ vựng"
        let title = "Scrollingo • \(category)"
        let subtitle = wordSnapshot.ipa.isEmpty ? wordSnapshot.word : "\(wordSnapshot.word)  \(wordSnapshot.ipa)"
        var bodyLines: [String] = [wordSnapshot.vietnameseMeaning]
        if !wordSnapshot.exampleSentence.isEmpty {
            bodyLines.append("VD: \(wordSnapshot.exampleSentence)")
        }
        let body = bodyLines.joined(separator: "\n")
        return (title, subtitle, body)
    }

    public static func formatPayload(wordSnapshots: [NotificationWordSnapshot]) -> (title: String, subtitle: String, body: String) {
        guard let first = wordSnapshots.first else {
            return ("Scrollingo • Nhắc từ mới", "", "")
        }
        if wordSnapshots.count == 1 {
            return formatPayload(wordSnapshot: first)
        }
        let allNew = wordSnapshots.allSatisfy { $0.memoryLevel == .newWord }
        let actionWord = allNew ? "Nhắc" : "Ôn"
        let title = "Scrollingo • \(actionWord) \(wordSnapshots.count) \(allNew ? "từ mới" : "từ vựng")"
        let subtitle = wordSnapshots.map(\.word).joined(separator: " · ")
        let body = wordSnapshots.map { item in
            if item.ipa.isEmpty {
                return "• \(item.word): \(item.vietnameseMeaning)"
            }
            return "• \(item.word) \(item.ipa): \(item.vietnameseMeaning)"
        }.joined(separator: "\n")
        return (title, subtitle, body)
    }

    public static let studyReminderIdentifiers: [String] = [
        "scrollingo.notification.morning",
        "scrollingo.notification.midday",
        "scrollingo.notification.night"
    ]

    public static let legacyStudyReminderIdentifiers: [String] = [
        "vocabshield.notification.morning",
        "vocabshield.notification.midday",
        "vocabshield.notification.night"
    ]

    /// Danh sách khung giờ nhắc học đã khử trùng theo (giờ, phút) để không đặt lịch thông báo học trùng nhau
    /// và hoàn toàn tách biệt với thông báo "Cảnh báo sắp hết thời gian" của Screen Time.
    public static func resolvedStudyReminderSlots(
        for preference: NotificationPreference
    ) -> [(identifier: String, hour: Int, minute: Int)] {
        resolvedStudyReminderSlots(for: NotificationPreferenceSnapshot(from: preference))
    }

    public static func resolvedStudyReminderSlots(
        for preferenceSnapshot: NotificationPreferenceSnapshot
    ) -> [(identifier: String, hour: Int, minute: Int)] {
        guard preferenceSnapshot.isEnabled else { return [] }
        let candidates: [(enabled: Bool, identifier: String, hour: Int, minute: Int)] = [
            (preferenceSnapshot.morningEnabled, studyReminderIdentifiers[0], preferenceSnapshot.morningTimeHour, preferenceSnapshot.morningTimeMinute),
            (preferenceSnapshot.middayEnabled, studyReminderIdentifiers[1], preferenceSnapshot.middayTimeHour, preferenceSnapshot.middayTimeMinute),
            (preferenceSnapshot.nightEnabled, studyReminderIdentifiers[2], preferenceSnapshot.nightTimeHour, preferenceSnapshot.nightTimeMinute)
        ]
        var seenTimeKeys = Set<String>()
        var slots: [(identifier: String, hour: Int, minute: Int)] = []
        for item in candidates where item.enabled {
            let key = "\(item.hour):\(item.minute)"
            guard seenTimeKeys.insert(key).inserted else { continue }
            slots.append((item.identifier, item.hour, item.minute))
        }
        return slots
    }

    /// Lập lịch thông báo tự động hàng ngày cho các mốc Sáng/Trưa/Tối đã bật (không xóa thông báo Screen Time)
    @discardableResult
    public func scheduleDailyNotifications(
        preference: NotificationPreference,
        words: [VocabularyWord]
    ) async -> Int {
        let prefSnapshot = NotificationPreferenceSnapshot(from: preference)
        let wordSnapshots = words.map(NotificationWordSnapshot.init(from:))
        return await scheduleDailyNotifications(preferenceSnapshot: prefSnapshot, wordSnapshots: wordSnapshots)
    }

    @discardableResult
    public func scheduleDailyNotifications(
        preferenceSnapshot: NotificationPreferenceSnapshot,
        wordSnapshots: [NotificationWordSnapshot]
    ) async -> Int {
        guard preferenceSnapshot.isEnabled, !wordSnapshots.isEmpty else {
            cancelStudyReminderNotifications()
            return 0
        }

        // Chỉ hủy các thông báo Nhắc học cũ để không đụng thông báo "Cảnh báo sắp hết thời gian"
        cancelStudyReminderNotifications()

        let prioritizedWords = selectWordsForScheduling(words: wordSnapshots, prioritizeDue: preferenceSnapshot.prioritizeDueWords)
        guard !prioritizedWords.isEmpty else { return 0 }

        let slots = Self.resolvedStudyReminderSlots(for: preferenceSnapshot)
        let batchSize = min(preferenceSnapshot.wordsPerNotification, prioritizedWords.count)
        var scheduledCount = 0

        for slot in slots {
            var chosenBatch: [NotificationWordSnapshot] = []
            chosenBatch.reserveCapacity(batchSize)
            let startOffset = scheduledCount * batchSize
            for i in 0..<batchSize {
                chosenBatch.append(prioritizedWords[(startOffset + i) % prioritizedWords.count])
            }
            if scheduleNotification(
                identifier: slot.identifier,
                wordSnapshots: chosenBatch,
                hour: slot.hour,
                minute: slot.minute,
                soundEnabled: preferenceSnapshot.soundEnabled
            ) {
                scheduledCount += 1
            }
        }

        return scheduledCount
    }

    /// Chỉ hủy các thông báo nhắc học & ôn từ của Scrollingo (kể cả định danh cũ VocabShield),
    /// giữ nguyên cảnh báo sắp hết giờ Screen Time.
    public func cancelStudyReminderNotifications() {
        center.removePendingNotificationRequests(
            withIdentifiers: Self.studyReminderIdentifiers + Self.legacyStudyReminderIdentifiers
        )
        center.removeDeliveredNotifications(withIdentifiers: Self.legacyStudyReminderIdentifiers)
    }

    /// Dọn sạch các thông báo nhắc học mang định danh cũ (`vocabshield.notification.*`) đã lên lịch hoặc đã gửi trước đây.
    public func cleanupLegacyStudyReminders() {
        center.removePendingNotificationRequests(withIdentifiers: Self.legacyStudyReminderIdentifiers)
        center.removeDeliveredNotifications(withIdentifiers: Self.legacyStudyReminderIdentifiers)
    }

    /// Dọn các thông báo đã hiển thị từ bản build cũ để tránh tồn đọng thông báo khác chuẩn định dạng hoặc lưu cache icon cũ.
    public func purgeStaleDeliveredNotifications() {
        center.removeAllDeliveredNotifications()
    }

    /// Giữ tương thích chữ ký công khai cho callers/tests; chỉ xóa nhóm thông báo nhắc học.
    public func cancelAllScheduledNotifications() {
        cancelStudyReminderNotifications()
    }

    /// Tạo nội dung thông báo nhắc học đồng nhất (không đính kèm ảnh phụ bên phải; gom theo `studyThreadIdentifier`).
    public static func buildStudyReminderContent(
        word: VocabularyWord,
        soundEnabled: Bool
    ) -> UNMutableNotificationContent {
        buildStudyReminderContent(wordSnapshots: [NotificationWordSnapshot(from: word)], soundEnabled: soundEnabled)
    }

    public static func buildStudyReminderContent(
        wordSnapshots: [NotificationWordSnapshot],
        soundEnabled: Bool
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        let payload = formatPayload(wordSnapshots: wordSnapshots)

        content.title = payload.title
        content.subtitle = payload.subtitle
        content.body = payload.body
        content.threadIdentifier = Self.studyThreadIdentifier
        content.categoryIdentifier = Self.studyCategoryIdentifier
        if soundEnabled {
            content.sound = .default
        }
        if let primary = wordSnapshots.first {
            // Gắn UserInfo để phục vụ Deep Linking khi chạm vào thông báo
            content.userInfo = [
                "wordId": primary.id.uuidString,
                "word": primary.word
            ]
        }
        return content
    }

    // MARK: - Private Helpers

    private func selectWordsForScheduling(words: [NotificationWordSnapshot], prioritizeDue: Bool) -> [NotificationWordSnapshot] {
        if prioritizeDue {
            let now = Date()
            let due = words.filter { $0.nextReviewAt <= now }
            if !due.isEmpty {
                return due
            }
        }
        return words
    }

    private func scheduleNotification(
        identifier: String,
        wordSnapshots: [NotificationWordSnapshot],
        hour: Int,
        minute: Int,
        soundEnabled: Bool
    ) -> Bool {
        let content = Self.buildStudyReminderContent(wordSnapshots: wordSnapshots, soundEnabled: soundEnabled)

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.add(request) { error in
            if let error = error {
                print("Failed to add notification request \(identifier): \(error)")
            }
        }

        return true
    }

    /// Gửi một thông báo nhắc học thử nghiệm ngay sau `delaySeconds` để kiểm tra banner thực tế.
    @discardableResult
    public func sendPreviewStudyNotification(
        word: VocabularyWord,
        soundEnabled: Bool,
        delaySeconds: TimeInterval = 1.5
    ) async -> Bool {
        let snapshot = NotificationWordSnapshot(from: word)
        return await sendPreviewStudyNotification(
            wordSnapshots: [snapshot],
            soundEnabled: soundEnabled,
            delaySeconds: delaySeconds
        )
    }

    @discardableResult
    public func sendPreviewStudyNotification(
        wordSnapshots: [NotificationWordSnapshot],
        soundEnabled: Bool,
        delaySeconds: TimeInterval = 1.5
    ) async -> Bool {
        var status = await checkAuthorizationStatus()
        if status == .notDetermined {
            let granted = await requestAuthorization()
            if !granted { return false }
            status = await checkAuthorizationStatus()
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else {
            return false
        }

        registerNotificationCategories()
        center.removePendingNotificationRequests(withIdentifiers: [Self.previewNotificationIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.previewNotificationIdentifier])

        let content = Self.buildStudyReminderContent(wordSnapshots: wordSnapshots, soundEnabled: soundEnabled)
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1.0, delaySeconds),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: Self.previewNotificationIdentifier,
            content: content,
            trigger: trigger
        )
        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    @MainActor
    private static var lastAutoRefreshDate: Date = .distantPast

    /// Tự động làm mới bộ từ nhắc học hằng ngày sau khi người dùng học/ôn (chỉ chạy khi đã có quyền thông báo và giới hạn tối thiểu 120s/lần).
    @MainActor
    public func refreshScheduledWordsIfAuthorized(context: ModelContext, now: Date = Date()) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        guard now.timeIntervalSince(Self.lastAutoRefreshDate) >= 120 else {
            return
        }
        guard let pref = (try? context.fetch(FetchDescriptor<NotificationPreference>()))?.first,
              pref.isEnabled else {
            return
        }

        var descriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.nextReviewAt, order: .forward)]
        )
        descriptor.fetchLimit = 60
        let fetched = ((try? context.fetch(descriptor)) ?? []).filter { $0.isEligibleForActiveStudy }
        let nonConnectors = fetched.filter { !QuizEngine.isConnectorOrDiscourseWord($0) }
        let pool = nonConnectors.isEmpty ? fetched : nonConnectors
        guard !pool.isEmpty else { return }

        // Xoay nhẹ danh sách theo ngày + giờ hiện tại để các mốc Sáng/Trưa/Tối luôn đổi từ mới mẻ
        let dayHourSeed = (Calendar.current.ordinality(of: .day, in: .year, for: now) ?? 0)
            + Calendar.current.component(.hour, from: now)
        let offset = dayHourSeed % pool.count
        let rotatedPool = Array(pool[offset...] + pool[..<offset])

        let prefSnapshot = NotificationPreferenceSnapshot(from: pref)
        let wordSnapshots = rotatedPool.map(NotificationWordSnapshot.init(from:))

        Self.lastAutoRefreshDate = now
        Task {
            let status = await checkAuthorizationStatus()
            guard status == .authorized || status == .provisional || status == .ephemeral else {
                return
            }
            _ = await scheduleDailyNotifications(preferenceSnapshot: prefSnapshot, wordSnapshots: wordSnapshots)
        }
    }
}
