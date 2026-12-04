import Foundation
import AppIntents

/// Kho lưu trữ nhẹ dùng chung qua App Group để Siri Shortcuts / Spotlight / Control Widget (iOS 18+)
/// kích hoạt chế độ "Ôn nhanh 3 từ đến hạn" khi mở Scrollingo mà không bao giờ ghi hay nâng bậc SRS.
public enum ScrollingoShortcutPendingRequestStore {
    public static let appGroupID = "group.com.vocabshield.app"
    public static let pendingCountKey = "scrollingo.shortcut.pendingDueReviewCount"
    public static let pendingTimestampKey = "scrollingo.shortcut.pendingDueReviewRequestedAt"
    public static let dueReviewNotificationName = Notification.Name("scrollingoStartDueReviewFromNotification")

    public static func requestQuickDueReview(count: Int = 3, defaults: UserDefaults? = UserDefaults(suiteName: appGroupID)) {
        let clamped = max(1, min(10, count))
        defaults?.set(clamped, forKey: pendingCountKey)
        defaults?.set(Date().timeIntervalSince1970, forKey: pendingTimestampKey)
    }

    public static func consumePendingQuickDueReviewCount(
        now: Date = Date(),
        defaults: UserDefaults? = UserDefaults(suiteName: appGroupID)
    ) -> Int? {
        guard let defaults else { return nil }
        let count = defaults.integer(forKey: pendingCountKey)
        let ts = defaults.double(forKey: pendingTimestampKey)
        guard count > 0 else { return nil }
        defaults.removeObject(forKey: pendingCountKey)
        defaults.removeObject(forKey: pendingTimestampKey)
        if ts > 0 && now.timeIntervalSince1970 - ts > 120 {
            return nil
        }
        return count
    }
}

/// App Intent iOS 17+ cho Spotlight, Siri Shortcuts và Control Widget iOS 18+:
/// chỉ mở luồng ôn tối đa 3 từ đã học đang đến hạn, KHÔNG bao giờ đưa New Word vào và KHÔNG tự cộng điểm SRS.
@available(iOS 17.0, *)
public struct QuickReviewDueWordsIntent: AppIntent {
    public static let title: LocalizedStringResource = "Ôn nhanh 3 từ đến hạn"
    public static let description = IntentDescription("Mở Scrollingo để ôn nhanh tối đa 3 từ đã học đang đến hạn.")
    public static let openAppWhenRun: Bool = true

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        ScrollingoShortcutPendingRequestStore.requestQuickDueReview(count: 3)
        NotificationCenter.default.post(
            name: ScrollingoShortcutPendingRequestStore.dueReviewNotificationName,
            object: nil,
            userInfo: [
                "maxCount": 3,
                "dueOnly": true
            ]
        )
        return .result()
    }
}

@available(iOS 17.0, *)
public struct ScrollingoAppShortcutsProvider: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickReviewDueWordsIntent(),
            phrases: [
                "Ôn nhanh 3 từ đến hạn trong \(.applicationName)",
                "Ôn từ đến hạn với \(.applicationName)",
                "Quick review in \(.applicationName)"
            ],
            shortTitle: "Ôn nhanh 3 từ đến hạn",
            systemImageName: "bolt.circle.fill"
        )
    }
}
