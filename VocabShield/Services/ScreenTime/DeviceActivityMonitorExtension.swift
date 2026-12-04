import Foundation
import DeviceActivity
import ManagedSettings
import UserNotifications

/// DeviceActivityMonitor implementation cho Scrollingo (V8.0 §6.1, §8, §11).
/// Khi một event đạt ngưỡng:
/// 1. Kiểm tra nếu là callback cũ trong lúc đang mở khóa hợp lệ thì bỏ qua (§8.2).
/// 2. Xác định đúng AppLimitRule từ `monitored_event_targets`.
/// 3. Tạo hoặc cập nhật `PendingVocabularyChallenge` (không tạo bản ghi trùng).
/// 4. Áp dụng Shield cho đúng `ApplicationToken` trong `ManagedSettingsStore(named: .scrollingo)`.
open class ScrollingoDeviceActivityMonitor: DeviceActivityMonitor {
    public override init() {
        super.init()
    }

    open override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        SharedScreenTimeStore.shared.recordEvent(name: "INTERVAL_DID_START", details: activity.rawValue)
    }

    open override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        SharedScreenTimeStore.shared.recordEvent(name: "INTERVAL_DID_END", details: activity.rawValue)
        if activity.rawValue == ScreenTimeConstants.emergencyActivityRawName {
            SharedScreenTimeStore.shared.reapplyShieldsAfterEmergencyIfNeeded(trigger: "intervalDidEnd")
        }
    }

    open override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)

        let shared = SharedScreenTimeStore.shared
        let isRewardActivity = ScreenTimeConstants.isRewardActivity(activity.rawValue)
            || event.rawValue.hasPrefix(ScreenTimeConstants.rewardEventPrefix)

        var tokens = Set<ApplicationToken>()
        var matchedTarget: MonitoredEventTarget?
        var matchedRuleID: String?
        var errorText: String?

        let targets = shared.eventTargets()
        if let directTarget = targets[event.rawValue] {
            matchedTarget = directTarget
            matchedRuleID = directTarget.ruleID
            if let token = try? PropertyListDecoder().decode(ApplicationToken.self, from: directTarget.tokenData) {
                tokens.insert(token)
            } else {
                errorText = "Không giải mã được ApplicationToken của rule \(directTarget.ruleID)"
            }
        } else if isRewardActivity {
            // Hết thời gian thưởng: kiểm tra rule tương ứng hoặc toàn bộ rule đang hoạt động
            let extractedRuleID = event.rawValue.replacingOccurrences(of: ScreenTimeConstants.rewardEventPrefix, with: "")
            if let byRule = targets.values.first(where: { $0.ruleID == extractedRuleID }) {
                matchedTarget = byRule
                matchedRuleID = byRule.ruleID
                if let token = try? PropertyListDecoder().decode(ApplicationToken.self, from: byRule.tokenData) {
                    tokens.insert(token)
                }
            } else {
                tokens = shared.getActiveApplicationTokens()
                matchedRuleID = "reward(all-active)"
                if tokens.isEmpty {
                    errorText = "Không có ApplicationToken đang hoạt động cho phiên thưởng"
                }
            }
        } else {
            errorText = "Không tìm thấy rule cho event \(event.rawValue)"
        }

        // Chỉ chống dội callback trùng ngay tức thì (< 8 giây) vừa mới bấm mở khóa xong;
        // mọi ngưỡng 5 phút hoặc 40 phút thật sự đều phải gỡ cửa sổ tạm mở khóa và áp dụng Shield ngay (§2 & §7).
        if !isRewardActivity,
           let ruleID = matchedRuleID,
           shared.isRuleCurrentlyUnlocked(ruleID: ruleID),
           let lastUnlockAt = shared.date("last_unlock_granted_at"),
           Date().timeIntervalSince(lastUnlockAt) < 8 {
            shared.recordEvent(
                name: "STALE_THRESHOLD_IGNORED_DURING_UNLOCK",
                details: "activity=\(activity.rawValue) event=\(event.rawValue) rule=\(ruleID)"
            )
            return
        }

        if let ruleID = matchedRuleID {
            shared.clearRuleUnlockWindow(ruleID: ruleID)
            shared.clearWarningCycle(ruleID: ruleID)
        }

        shared.recordThresholdCallback(
            activity: activity.rawValue,
            event: event.rawValue,
            matchedRuleID: matchedRuleID,
            error: errorText,
            isNextThreshold: isRewardActivity
        )

        guard !tokens.isEmpty else {
            shared.recordShieldError(errorText ?? "Không có token để Shield")
            return
        }

        let resolvedDisplayName = Self.resolveAppName(from: tokens.first, fallback: matchedTarget?.appDisplayName)

        let requiredQuestionCount = shared.shieldQuizQuestionCount

        // §6.1: Tạo hoặc cập nhật PendingVocabularyChallenge (idempotent, không tạo trùng)
        if let target = matchedTarget {
            shared.upsertPendingChallenge(
                ruleID: target.ruleID,
                tokenData: target.tokenData,
                appDisplayName: resolvedDisplayName,
                monitoringEventID: event.rawValue,
                requiredQuestionCount: requiredQuestionCount,
                rewardDurationSeconds: target.rewardSeconds
            )
        } else {
            for data in shared.getActiveApplicationTokensData() {
                let tokenRef = SharedScreenTimeStore.shortHash(data)
                shared.upsertPendingChallenge(
                    ruleID: matchedRuleID ?? "token-\(tokenRef)",
                    tokenData: data,
                    appDisplayName: resolvedDisplayName,
                    monitoringEventID: event.rawValue,
                    requiredQuestionCount: requiredQuestionCount,
                    rewardDurationSeconds: 2400
                )
            }
        }

        let store = shared.managedSettingsStore
        var shielded = store.shield.applications ?? Set<ApplicationToken>()
        shielded.formUnion(tokens)
        store.shield.applications = shielded

        shared.recordShieldApplied(
            requestedCount: tokens.count,
            totalShielded: shielded.count,
            command: "ManagedSettingsStore(named: \(ScreenTimeConstants.mainShieldStoreRawName)).shield.applications = \(shielded.count) token(s)",
            storeName: ScreenTimeConstants.mainShieldStoreRawName,
            isReapplied: isRewardActivity
        )

        sendLocalShieldNotification(appName: resolvedDisplayName, requiredQuestionCount: requiredQuestionCount)
    }

    open override func intervalWillStartWarning(for activity: DeviceActivityName) {
        super.intervalWillStartWarning(for: activity)
        SharedScreenTimeStore.shared.recordEvent(name: "INTERVAL_WILL_START_WARNING", details: activity.rawValue)
    }

    open override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        SharedScreenTimeStore.shared.recordEvent(name: "INTERVAL_WILL_END_WARNING", details: activity.rawValue)
    }

    open override func eventWillReachThresholdWarning(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventWillReachThresholdWarning(event, activity: activity)

        let shared = SharedScreenTimeStore.shared
        let targets = shared.eventTargets()
        let directTarget = targets[event.rawValue]
        let extractedRuleID = event.rawValue
            .replacingOccurrences(of: ScreenTimeConstants.limitEventPrefix, with: "")
            .replacingOccurrences(of: ScreenTimeConstants.rewardEventPrefix, with: "")
        let matchedTarget = directTarget ?? targets.values.first(where: { $0.ruleID == extractedRuleID })
        let matchedRuleID = matchedTarget?.ruleID ?? extractedRuleID
        let decodedToken = matchedTarget.flatMap { try? PropertyListDecoder().decode(ApplicationToken.self, from: $0.tokenData) }
        let appName = Self.resolveAppName(from: decodedToken, fallback: matchedTarget?.appDisplayName)
        let isRewardActivity = ScreenTimeConstants.isRewardActivity(activity.rawValue)
            || event.rawValue.hasPrefix(ScreenTimeConstants.rewardEventPrefix)
        let limitSecs = isRewardActivity
            ? (matchedTarget?.rewardSeconds ?? 2400)
            : (matchedTarget?.thresholdSeconds ?? 300)
        let leadSecs = shared.effectiveWarningSeconds(forLimitSeconds: limitSecs) ?? shared.preWarningLeadSeconds

        // §4: Không gửi cảnh báo sau khi đã bắt đầu Quiz / đang bị khóa
        if shared.shouldSkipWarningBecauseQuizActive(ruleID: matchedRuleID) {
            shared.recordEvent(name: "WARNING_SKIPPED_QUIZ_ACTIVE", details: "rule=\(matchedRuleID) event=\(event.rawValue)")
            return
        }

        // §4: Không gửi cảnh báo trùng trong cùng chu kỳ
        if shared.hasSentWarningForCurrentCycle(ruleID: matchedRuleID, event: event.rawValue) {
            shared.recordEvent(name: "WARNING_SKIPPED_DUPLICATE", details: "rule=\(matchedRuleID) event=\(event.rawValue)")
            return
        }

        shared.markWarningSentForCurrentCycle(ruleID: matchedRuleID, event: event.rawValue)
        shared.recordWarningCallback(
            activity: activity.rawValue,
            event: event.rawValue,
            matchedRuleID: matchedRuleID,
            leadSeconds: leadSecs
        )

        guard shared.isPreWarningEnabled else { return }
        sendPreWarningNotification(appName: appName, leadSeconds: leadSecs)
    }

    private static func resolveAppName(from token: ApplicationToken?, fallback: String?) -> String {
        if let token,
           let localized = Application(token: token).localizedDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !localized.isEmpty {
            return localized
        }
        if let fallback = fallback?.trimmingCharacters(in: .whitespacesAndNewlines),
           !fallback.isEmpty,
           fallback != "Ứng dụng được bảo vệ",
           fallback != "Ứng dụng đã chọn" {
            return fallback
        }
        return "ứng dụng giải trí"
    }

    private func sendPreWarningNotification(appName: String, leadSeconds: Int) {
        let shared = SharedScreenTimeStore.shared
        let bodyText: String
        if leadSeconds >= 60 {
            let minutes = max(1, leadSeconds / 60)
            bodyText = "Bạn còn khoảng \(minutes) phút trước khi học từ vựng!"
        } else {
            bodyText = "Bạn còn khoảng \(leadSeconds) giây trước khi học từ vựng!"
        }

        let content = UNMutableNotificationContent()
        content.title = "Scrollingo • Sắp hết giờ giải trí"
        content.body = bodyText
        content.threadIdentifier = "scrollingo.screentime"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.userInfo = ["action": "preWarning", "appName": appName]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
        let request = UNNotificationRequest(
            identifier: "scrollingo_prewarning_\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
        shared.recordWarningNotificationRequested(appName: appName, leadSeconds: leadSeconds, body: bodyText)
    }

    private func sendLocalShieldNotification(appName: String, requiredQuestionCount: Int) {
        let count = max(1, requiredQuestionCount)
        let cleanApp = (appName.isEmpty || appName == "Ứng dụng được bảo vệ" || appName == "Ứng dụng đã chọn")
            ? "ứng dụng giải trí"
            : appName
        let content = UNMutableNotificationContent()
        content.title = "Scrollingo • Đến giờ ôn từ"
        content.body = "Hoàn thành \(count) từ vựng để tiếp tục mở \(cleanApp). Chạm để bắt đầu."
        content.threadIdentifier = "scrollingo.screentime"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.userInfo = ["action": "openChallenge"]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
        let request = UNNotificationRequest(
            identifier: "scrollingo_shield_\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }
}

public typealias VocabShieldDeviceActivityMonitor = ScrollingoDeviceActivityMonitor
