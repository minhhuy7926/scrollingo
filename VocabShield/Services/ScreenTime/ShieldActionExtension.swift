import Foundation
import ManagedSettings
import UserNotifications

/// ShieldActionDelegate cho Scrollingo (V14.0 §2)
/// Xử lý khi người dùng nhấn "Bắt đầu học" hoặc "Đóng" trên màn hình Shield
open class ScrollingoShieldActionDelegate: ShieldActionDelegate {
    public override init() {
        super.init()
    }

    /// Trả về `ShieldActionResponse` cho nút "Bắt đầu học":
    /// - Trên iOS 26.5+ runtime (`ManagedSettings.tbd` export symbol `_$s15ManagedSettings20ShieldActionResponseO23openParentalControlsAppyA2CmFWC`),
    ///   `ShieldActionResponse` conform `RawRepresentable (RawValue == Int)` với `rawValue == 3` là `.openParentalControlsApp`
    ///   (0 = .none, 1 = .close, 2 = .defer, 3 = .openParentalControlsApp).
    /// - Sử dụng public API `ShieldActionResponse(rawValue: 3)` để kiểm tra và kích hoạt `.openParentalControlsApp` nếu runtime hỗ trợ,
    ///   hoặc fallback sang `.defer` nếu nil.
    public static func resolvePrimaryActionResponse() -> (response: ShieldActionResponse, isDirectOpenSupported: Bool) {
        #if DEBUG
        if let openAppResponse = ShieldActionResponse(rawValue: 3) {
            return (openAppResponse, true)
        }
        #endif
        return (.defer, false)
    }

    open override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        let shared = SharedScreenTimeStore.shared
        let tokenData = (try? PropertyListEncoder().encode(application)) ?? Data()
        let tokenRef = SharedScreenTimeStore.shortHash(tokenData)

        switch action {
        case .primaryButtonPressed:
            let challenge: PendingVocabularyChallenge
            let requiredCount = shared.shieldQuizQuestionCount
            if let matched = shared.findTarget(forTokenData: tokenData) {
                challenge = shared.upsertPendingChallenge(
                    ruleID: matched.target.ruleID,
                    tokenData: tokenData,
                    appDisplayName: matched.target.appDisplayName,
                    monitoringEventID: matched.eventName,
                    requiredQuestionCount: requiredCount,
                    rewardDurationSeconds: matched.target.rewardSeconds,
                    markPrimaryPressed: true
                )
            } else {
                challenge = shared.upsertPendingChallenge(
                    ruleID: "token-\(tokenRef)",
                    tokenData: tokenData,
                    appDisplayName: "Ứng dụng bị giới hạn",
                    monitoringEventID: "shield.action.\(tokenRef)",
                    requiredQuestionCount: requiredCount,
                    rewardDurationSeconds: 2400,
                    markPrimaryPressed: true
                )
            }

            shared.recordEvent(
                name: "SHIELD_BUTTON_PRESSED",
                details: "button=primary challenge=\(challenge.id.uuidString.prefix(8)) rule=\(challenge.appLimitRuleID) tokenRef=\(tokenRef)"
            )
            shared.recordEvent(
                name: "SHIELD_PRIMARY_BUTTON_PRESSED",
                details: "challenge=\(challenge.id.uuidString.prefix(8)) rule=\(challenge.appLimitRuleID) tokenRef=\(tokenRef)"
            )

            let resolved = Self.resolvePrimaryActionResponse()
            shared.recordEvent(
                name: "OPEN_PARENTAL_CONTROLS_REQUESTED",
                details: "rule=\(challenge.appLimitRuleID) rawValue=\(resolved.response.rawValue) directOpenSupported=\(resolved.isDirectOpenSupported)"
            )

            if resolved.isDirectOpenSupported {
                shared.recordEvent(
                    name: "OPEN_PARENTAL_CONTROLS_RESULT",
                    details: "invoking_openParentalControlsApp_rawValue_3_with_notification_fallback"
                )
                shared.recordEvent(
                    name: "SHIELD_ACTION_RESPONSE",
                    details: "action=primary response=openParentalControlsApp(rawValue=3) rule=\(challenge.appLimitRuleID)"
                )
            } else {
                shared.recordEvent(
                    name: "OPEN_PARENTAL_CONTROLS_RESULT",
                    details: "unavailable_in_runtime_using_defer_and_time_sensitive_banner"
                )
                shared.recordEvent(
                    name: "SHIELD_ACTION_RESPONSE",
                    details: "action=primary response=defer rule=\(challenge.appLimitRuleID)"
                )
            }

            // Gửi thông báo deep link dự phòng (fallback) trước khi gọi completionHandler(resolved.response)
            // để nếu .openParentalControlsApp mở thẳng Scrollingo thì NotificationDelegate hiển thị nhẹ hoặc bỏ qua,
            // còn nếu FamilyControls (.individual) trên thiết bị không tự foreground app thì người dùng vẫn có banner tức thì.
            sendImmediateChallengeNotification(for: challenge) {
                completionHandler(resolved.response)
            }

        case .secondaryButtonPressed:
            shared.recordEvent(
                name: "SHIELD_BUTTON_PRESSED",
                details: "button=secondary tokenRef=\(tokenRef)"
            )
            shared.recordEvent(
                name: "SHIELD_ACTION_SECONDARY",
                details: "tokenRef=\(tokenRef) action=close"
            )
            shared.recordEvent(
                name: "SHIELD_ACTION_RESPONSE",
                details: "action=secondary response=close tokenRef=\(tokenRef)"
            )
            completionHandler(.close)

        @unknown default:
            completionHandler(.close)
        }
    }

    open override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        SharedScreenTimeStore.shared.recordEvent(
            name: "SHIELD_ACTION_WEB",
            details: "action=\(action == .primaryButtonPressed ? "primary" : "secondary")"
        )
        completionHandler(.close)
    }

    open override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        SharedScreenTimeStore.shared.recordEvent(
            name: "SHIELD_ACTION_CATEGORY",
            details: "action=\(action == .primaryButtonPressed ? "primary" : "secondary")"
        )
        completionHandler(.close)
    }

    private func sendImmediateChallengeNotification(
        for challenge: PendingVocabularyChallenge,
        completion: @escaping () -> Void
    ) {
        let appTitle = (challenge.appDisplayName.isEmpty || challenge.appDisplayName == "Ứng dụng được bảo vệ" || challenge.appDisplayName == "Ứng dụng đã chọn")
            ? "ứng dụng giải trí"
            : challenge.appDisplayName
        let questionCount = max(1, challenge.requiredQuestionCount)
        let rewardMins = max(1, challenge.rewardDurationSeconds / 60)
        let content = UNMutableNotificationContent()
        content.title = "Scrollingo • Mở khóa ứng dụng"
        content.body = "Hoàn thành \(questionCount) từ vựng để mở khóa \(appTitle) (+\(rewardMins) phút)."
        content.threadIdentifier = "scrollingo.screentime"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.userInfo = [
            "action": "openChallenge",
            "challengeID": challenge.id.uuidString,
            "ruleID": challenge.appLimitRuleID
        ]

        let center = UNUserNotificationCenter.current()
        let identifier = "scrollingo_open_challenge"
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: nil
        )

        let lock = NSLock()
        var didComplete = false
        let finishOnce: (String) -> Void = { status in
            lock.lock()
            let shouldRun = !didComplete
            didComplete = true
            lock.unlock()
            if shouldRun {
                SharedScreenTimeStore.shared.recordEvent(
                    name: "SHIELD_NOTIFICATION_DISPATCHED",
                    details: "challenge=\(challenge.id.uuidString.prefix(8)) rule=\(challenge.appLimitRuleID) status=\(status)"
                )
                completion()
            }
        }

        DispatchQueue.global().asyncAfter(deadline: .now() + 0.35) {
            finishOnce("timeout_fallback")
        }

        center.add(request) { error in
            if let error {
                finishOnce("error:\(error.localizedDescription)")
            } else {
                finishOnce("delivered")
            }
        }
    }
}

public typealias VocabShieldActionDelegate = ScrollingoShieldActionDelegate
