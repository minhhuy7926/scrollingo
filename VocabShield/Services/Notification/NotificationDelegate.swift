import Foundation
import UserNotifications

/// Tên sự kiện thông báo deep link khi chạm vào push notification
public extension Notification.Name {
    static let scrollingoOpenWord = Notification.Name("scrollingoOpenWordNotification")
    static let scrollingoOpenChallenge = Notification.Name("scrollingoOpenChallengeNotification")
    static let scrollingoStartFirstNewWordLesson = Notification.Name("scrollingoStartFirstNewWordLessonNotification")
    static let scrollingoOpenQuickAudioReview = Notification.Name("scrollingoOpenQuickAudioReviewNotification")
    static let scrollingoStartDueReviewFromNotification = Notification.Name("scrollingoStartDueReviewFromNotification")
    static let scrollingoOpenWordDetail = Notification.Name("scrollingoOpenWordDetailNotification")
    static let vocabShieldOpenWord = scrollingoOpenWord
    static let vocabShieldOpenChallenge = scrollingoOpenChallenge
}

/// Delegate xử lý tương tác thông báo hệ thống và Deep Linking
public final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let shared = NotificationDelegate()

    public override init() {
        super.init()
    }

    /// Cấu hình hiển thị thông báo ngay cả khi ứng dụng đang mở ở tiền cảnh (Foreground)
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let userInfo = notification.request.content.userInfo
        if let action = userInfo["action"] as? String, action == "openChallenge" {
            // Nếu Scrollingo đã được mở trực tiếp ở foreground (nhờ .openParentalControlsApp),
            // kích hoạt mở thẳng Quiz ngay lập tức và ẩn banner thông báo dự phòng để không làm phiền người dùng.
            Task { @MainActor in
                ScreenTimeMonitoringCoordinator.shared.refreshPendingChallenges(autoPresentIfRequested: true)
                if ScreenTimeMonitoringCoordinator.shared.activeQuizChallenge == nil,
                   let first = ScreenTimeMonitoringCoordinator.shared.pendingChallenges.first {
                    ScreenTimeMonitoringCoordinator.shared.beginQuiz(for: first)
                }
            }
            completionHandler([])
            return
        }
        completionHandler([.banner, .sound, .badge])
    }

    /// Xử lý phản hồi khi người dùng chạm vào thông báo hoặc nút action (CHỈ mở đúng chế độ hoặc nhắc lại, TUYỆT ĐỐI không nâng bậc SRS).
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let actionID = response.actionIdentifier
        let content = response.notification.request.content

        if actionID == NotificationScheduler.studyActionSnoozeTonightIdentifier {
            Task {
                await NotificationScheduler.shared.scheduleTonightSnoozeReminder(from: content)
                completionHandler()
            }
            return
        }

        Task { @MainActor in
            Self.handleStudyNotificationAction(actionIdentifier: actionID, userInfo: userInfo)
            completionHandler()
        }
    }

    /// Bộ định tuyến hành động thông báo thuần túy UI/điều hướng: không bao giờ ghi ReviewRecord, XP hoặc thay đổi `nextReviewAt`/`memoryLevel`.
    @MainActor
    public static func handleStudyNotificationAction(
        actionIdentifier: String,
        userInfo: [AnyHashable: Any]
    ) {
        if actionIdentifier == NotificationScheduler.studyActionSnoozeTonightIdentifier ||
            actionIdentifier == NotificationScheduler.legacyActionRememberedIdentifier {
            // Không nâng bậc ghi nhớ SRS hoặc cộng XP cho thao tác phụ / legacy.
            return
        }

        if actionIdentifier == NotificationScheduler.studyActionReviewNowIdentifier {
            NotificationCenter.default.post(
                name: .scrollingoStartDueReviewFromNotification,
                object: nil,
                userInfo: ["maxCount": 5]
            )
            return
        }

        if actionIdentifier == NotificationScheduler.studyActionQuick30sIdentifier {
            NotificationCenter.default.post(
                name: .scrollingoOpenQuickAudioReview,
                object: nil,
                userInfo: userInfo
            )
            return
        }

        if let action = userInfo["action"] as? String, action == "openChallenge" {
            let ruleID = (userInfo["ruleID"] as? String) ?? "unknown"
            SharedScreenTimeStore.shared.recordEvent(
                name: "NOTIFICATION_CHALLENGE_TAPPED",
                details: "rule=\(ruleID)"
            )
            ScreenTimeMonitoringCoordinator.shared.refreshPendingChallenges(autoPresentIfRequested: true)
            if ScreenTimeMonitoringCoordinator.shared.activeQuizChallenge == nil,
               let first = ScreenTimeMonitoringCoordinator.shared.pendingChallenges.first {
                ScreenTimeMonitoringCoordinator.shared.beginQuiz(for: first)
            }
            NotificationCenter.default.post(
                name: .scrollingoOpenChallenge,
                object: nil,
                userInfo: userInfo
            )
        } else if (userInfo["wordId"] as? String) != nil || (userInfo["word"] as? String) != nil {
            var payload: [AnyHashable: Any] = [:]
            if let wordIdString = userInfo["wordId"] as? String,
               let wordId = UUID(uuidString: wordIdString) {
                payload["wordId"] = wordId
            }
            if let wordTerm = (userInfo["word"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !wordTerm.isEmpty {
                payload["term"] = wordTerm
            }
            if !payload.isEmpty {
                NotificationCenter.default.post(
                    name: .scrollingoOpenWord,
                    object: nil,
                    userInfo: payload
                )
                NotificationCenter.default.post(
                    name: .scrollingoOpenWordDetail,
                    object: nil,
                    userInfo: payload
                )
            }
        }
    }
}
