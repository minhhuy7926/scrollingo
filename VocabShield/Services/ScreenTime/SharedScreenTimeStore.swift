import Foundation
import CryptoKit
#if canImport(UIKit)
import UIKit
#endif
#if canImport(UserNotifications)
import UserNotifications
#endif
#if canImport(ManagedSettings)
import ManagedSettings

extension ManagedSettingsStore.Name {
    /// Store chính: chỉ DeviceActivityMonitor extension (khi đạt ngưỡng) và luồng mở khóa Quiz ghi vào đây.
    public static let scrollingo = ManagedSettingsStore.Name("com.vocabshield.shield")
    /// Store riêng cho Debug Shield Test — tách biệt để gỡ thử nghiệm không ảnh hưởng Shield thật.
    public static let scrollingoDebug = ManagedSettingsStore.Name("com.vocabshield.debugshield")

    public static let vocabShield = scrollingo
    public static let vocabShieldDebug = scrollingoDebug
}
#endif

/// Đích của một DeviceActivityEvent: event nào ứng với rule nào và token nào.
/// Được main app ghi khi đăng ký monitoring, extension đọc khi `eventDidReachThreshold`.
public struct MonitoredEventTarget: Codable, Equatable, Sendable {
    public let ruleID: String
    public let tokenData: Data
    public let thresholdSeconds: Int
    public let rewardSeconds: Int
    public let appDisplayName: String

    public init(
        ruleID: String,
        tokenData: Data,
        thresholdSeconds: Int,
        rewardSeconds: Int = 2400,
        appDisplayName: String = "Ứng dụng được bảo vệ"
    ) {
        self.ruleID = ruleID
        self.tokenData = tokenData
        self.thresholdSeconds = thresholdSeconds
        self.rewardSeconds = rewardSeconds
        self.appDisplayName = appDisplayName
    }
}

/// Trạng thái của một yêu cầu làm Quiz từ vựng để mở khóa ứng dụng (§6)
public enum PendingChallengeStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case inProgress
    case completed
    case cancelled
    case expired
}

/// Dữ liệu yêu cầu làm bài từ vựng khi ứng dụng bị Shield (§6)
public struct PendingVocabularyChallenge: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let appLimitRuleID: String
    public let applicationTokenReference: String
    public let tokenData: Data
    public var appDisplayName: String
    public let monitoringEventID: String
    public let createdAt: Date
    public var requiredQuestionCount: Int
    public let rewardDurationSeconds: Int
    public var challengeStatus: PendingChallengeStatus
    public let configurationRevision: Int
    public var primaryButtonPressedAt: Date?

    public init(
        id: UUID = UUID(),
        appLimitRuleID: String,
        applicationTokenReference: String,
        tokenData: Data,
        appDisplayName: String = "Ứng dụng bị giới hạn",
        monitoringEventID: String,
        createdAt: Date = Date(),
        requiredQuestionCount: Int = 3,
        rewardDurationSeconds: Int = 2400,
        challengeStatus: PendingChallengeStatus = .pending,
        configurationRevision: Int = 1,
        primaryButtonPressedAt: Date? = nil
    ) {
        self.id = id
        self.appLimitRuleID = appLimitRuleID
        self.applicationTokenReference = applicationTokenReference
        self.tokenData = tokenData
        self.appDisplayName = appDisplayName
        self.monitoringEventID = monitoringEventID
        self.createdAt = createdAt
        self.requiredQuestionCount = requiredQuestionCount
        self.rewardDurationSeconds = rewardDurationSeconds
        self.challengeStatus = challengeStatus
        self.configurationRevision = configurationRevision
        self.primaryButtonPressedAt = primaryButtonPressedAt
    }

    #if canImport(ManagedSettings)
    public var applicationToken: ApplicationToken? {
        guard !tokenData.isEmpty else { return nil }
        return try? PropertyListDecoder().decode(ApplicationToken.self, from: tokenData)
    }
    #endif
}

/// Hằng số dùng chung giữa main app và các extension.
public enum ScreenTimeConstants {
    public static let limitActivityRawName = "com.vocabshield.monitoring"
    public static let rewardActivityRawName = "com.vocabshield.reward"
    public static let rewardActivityPrefix = "com.vocabshield.reward."
    public static let emergencyActivityRawName = "com.vocabshield.emergency"
    public static let rewardEventRawName = "com.vocabshield.reward.threshold"
    public static let limitEventPrefix = "com.vocabshield.limit."
    public static let rewardEventPrefix = "com.vocabshield.reward."
    public static let mainShieldStoreRawName = "com.vocabshield.shield"
    public static let debugShieldStoreRawName = "com.vocabshield.debugshield"

    public static func rewardActivityName(for ruleID: String?) -> String {
        guard let raw = ruleID?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !raw.isEmpty else {
            return rewardActivityRawName
        }
        return rewardActivityPrefix + raw
    }

    public static func isRewardActivity(_ rawName: String) -> Bool {
        rawName == rewardActivityRawName || rawName.hasPrefix(rewardActivityPrefix)
    }
}

/// Trình lưu trữ dùng chung giữa Main App và các Extension qua App Group (group.com.vocabshield.app)
public final class SharedScreenTimeStore: @unchecked Sendable {
    public static let shared = SharedScreenTimeStore()
    public static let appGroupID = "group.com.vocabshield.app"
    public static let maxLogEntries = 200
    public static let defaultShieldQuizQuestionCount: Int = 3
    public static let supportedShieldQuizQuestionCounts: [Int] = [1, 2, 3, 5, 8, 10]
    public static let shieldQuizQuestionCountKey = "shield_quiz_question_count"

    public static func clampedShieldQuizQuestionCount(_ count: Int) -> Int {
        min(10, max(1, count))
    }

    /// Các bộ đếm chẩn đoán bắt buộc (Diagnostics V2 §7.1, V8.0 §11, V9.0 §3-§9, V11.0 §9 & V12.0 §9)
    public static let trackedCounters: [String] = [
        "START_MONITORING_ATTEMPT",
        "START_MONITORING_SUCCESS",
        "START_MONITORING_FAILED",
        "START_MONITORING_SKIPPED_UNCHANGED",
        "STOP_MONITORING_REQUESTED",
        "CONFIGURATION_CHANGED",
        "WARNING_REACHED",
        "WARNING_NOTIFICATION_REQUESTED",
        "THRESHOLD_REACHED",
        "PENDING_CHALLENGE_CREATED",
        "PENDING_CHALLENGE_SAVED",
        "SHIELD_CONFIGURATION_REQUESTED",
        "SHIELD_BUTTON_PRESSED",
        "SHIELD_PRIMARY_BUTTON_PRESSED",
        "SHIELD_ACTION_RESPONSE",
        "OPEN_PARENTAL_CONTROLS_REQUESTED",
        "OPEN_PARENTAL_CONTROLS_RESULT",
        "APP_BECAME_ACTIVE",
        "PENDING_CHALLENGE_FOUND",
        "MAIN_APP_CHALLENGE_DETECTED",
        "QUIZ_PRESENTED",
        "QUIZ_AUTO_OPENED",
        "QUIZ_STARTED",
        "CHECK_BUTTON_TAPPED",
        "ANSWER_VALIDATION_STARTED",
        "ANSWER_VALIDATED",
        "REVIEW_SAVED",
        "QUESTION_ADVANCED",
        "QUIZ_COMPLETED",
        "CHALLENGE_COMPLETED",
        "UNLOCK_CREATED",
        "UNLOCK_SESSION_CREATED",
        "SHIELD_REMOVE_REQUESTED",
        "SHIELD_APPLIED",
        "SHIELD_REMOVED",
        "REWARD_MONITORING_STARTED",
        "UNLOCK_FAILED",
        "NEXT_THRESHOLD_REACHED",
        "SHIELD_REAPPLIED"
    ]

    #if canImport(ManagedSettings)
    public var managedSettingsStore: ManagedSettingsStore {
        ManagedSettingsStore(named: .scrollingo)
    }
    #endif

    private let defaults: UserDefaults?
    /// true nếu thực sự mở được App Group suite (không fallback sang .standard)
    public let isAppGroupSuiteAvailable: Bool
    private let lock = NSLock()

    public init(suiteName: String = SharedScreenTimeStore.appGroupID) {
        if let suite = UserDefaults(suiteName: suiteName) {
            self.defaults = suite
            self.isAppGroupSuiteAvailable = true
        } else {
            self.defaults = UserDefaults.standard
            self.isAppGroupSuiteAvailable = false
        }
    }

    /// Kiểm tra App Group container thật (không ghi log, không side effect)
    public var isAppGroupContainerAccessible: Bool {
        isAppGroupSuiteAvailable &&
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) != nil
    }

    // MARK: - Fingerprint (không log token thô)
    public static func shortHash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined().prefix(12).description
    }

    public static func shortHash(_ string: String) -> String {
        shortHash(Data(string.utf8))
    }

    // MARK: - Application Tokens Data
    public func saveActiveApplicationTokens(_ tokens: [Data]) {
        defaults?.set(tokens, forKey: "active_application_tokens_data")
    }

    public func getActiveApplicationTokensData() -> [Data] {
        defaults?.array(forKey: "active_application_tokens_data") as? [Data] ?? []
    }

    #if canImport(ManagedSettings)
    public func getActiveApplicationTokens() -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for data in getActiveApplicationTokensData() {
            if let token = try? PropertyListDecoder().decode(ApplicationToken.self, from: data) {
                tokens.insert(token)
            }
        }
        return tokens
    }

    public func setActiveApplicationTokens(_ tokens: Set<ApplicationToken>) {
        let datas = tokens.compactMap { try? PropertyListEncoder().encode($0) }
        saveActiveApplicationTokens(datas)
    }
    #endif

    // MARK: - Event → Rule mapping
    public func saveEventTargets(_ targets: [String: MonitoredEventTarget]) {
        let data = try? JSONEncoder().encode(targets)
        defaults?.set(data, forKey: "monitored_event_targets")
    }

    public func eventTargets() -> [String: MonitoredEventTarget] {
        guard let data = defaults?.data(forKey: "monitored_event_targets"),
              let targets = try? JSONDecoder().decode([String: MonitoredEventTarget].self, from: data) else {
            return [:]
        }
        return targets
    }

    public func findTarget(forTokenData tokenData: Data) -> (eventName: String, target: MonitoredEventTarget)? {
        for (eventName, target) in eventTargets() where target.tokenData == tokenData {
            return (eventName, target)
        }
        return nil
    }

    // MARK: - PendingVocabularyChallenge Management (§6)
    public func pendingChallenges() -> [PendingVocabularyChallenge] {
        guard let data = defaults?.data(forKey: "pending_vocabulary_challenges"),
              let list = try? JSONDecoder().decode([PendingVocabularyChallenge].self, from: data) else {
            return []
        }
        return list
    }

    public func savePendingChallenges(_ challenges: [PendingVocabularyChallenge]) {
        if let data = try? JSONEncoder().encode(challenges) {
            defaults?.set(data, forKey: "pending_vocabulary_challenges")
        }
    }

    /// Các challenge đang cần người dùng hoàn thành (.pending hoặc .inProgress)
    public func activePendingChallenges() -> [PendingVocabularyChallenge] {
        pendingChallenges().filter { $0.challengeStatus == .pending || $0.challengeStatus == .inProgress }
    }

    /// Số câu/từ người dùng cần trả lời mỗi lần làm Quiz mở khóa bảo vệ (1–10, mặc định: 3)
    public var shieldQuizQuestionCount: Int {
        get {
            guard defaults?.object(forKey: Self.shieldQuizQuestionCountKey) != nil else {
                return Self.defaultShieldQuizQuestionCount
            }
            let saved = defaults?.integer(forKey: Self.shieldQuizQuestionCountKey) ?? 0
            return saved > 0 ? Self.clampedShieldQuizQuestionCount(saved) : Self.defaultShieldQuizQuestionCount
        }
        set {
            defaults?.set(Self.clampedShieldQuizQuestionCount(newValue), forKey: Self.shieldQuizQuestionCountKey)
        }
    }

    /// Tạo hoặc cập nhật challenge cho một rule mà không tạo bản ghi trùng lặp (§6.1)
    @discardableResult
    public func upsertPendingChallenge(
        ruleID: String,
        tokenData: Data,
        appDisplayName: String = "Ứng dụng bị giới hạn",
        monitoringEventID: String,
        requiredQuestionCount: Int? = nil,
        rewardDurationSeconds: Int = 2400,
        markPrimaryPressed: Bool = false
    ) -> PendingVocabularyChallenge {
        lock.lock()
        var list = pendingChallenges()
        let tokenRef = Self.shortHash(tokenData)
        let rev = appliedRevision
        let resolvedQuestionCount = Self.clampedShieldQuizQuestionCount(requiredQuestionCount ?? shieldQuizQuestionCount)

        if let idx = list.firstIndex(where: {
            ($0.appLimitRuleID == ruleID || $0.applicationTokenReference == tokenRef) &&
            ($0.challengeStatus == .pending || $0.challengeStatus == .inProgress)
        }) {
            if appDisplayName != "Ứng dụng bị giới hạn" && !appDisplayName.isEmpty {
                list[idx].appDisplayName = appDisplayName
            }
            if list[idx].challengeStatus == .pending {
                list[idx].requiredQuestionCount = resolvedQuestionCount
            }
            if markPrimaryPressed {
                list[idx].primaryButtonPressedAt = Date()
            }
            let updated = list[idx]
            savePendingChallenges(list)
            lock.unlock()
            recordEvent(
                name: "PENDING_CHALLENGE_SAVED",
                details: "id=\(updated.id.uuidString.prefix(8)) rule=\(ruleID) tokenRef=\(tokenRef) status=\(updated.challengeStatus.rawValue) mode=updated"
            )
            return updated
        }

        let created = PendingVocabularyChallenge(
            appLimitRuleID: ruleID,
            applicationTokenReference: tokenRef,
            tokenData: tokenData,
            appDisplayName: appDisplayName,
            monitoringEventID: monitoringEventID,
            createdAt: Date(),
            requiredQuestionCount: resolvedQuestionCount,
            rewardDurationSeconds: rewardDurationSeconds,
            challengeStatus: .pending,
            configurationRevision: rev,
            primaryButtonPressedAt: markPrimaryPressed ? Date() : nil
        )
        list.insert(created, at: 0)
        if list.count > 30 {
            list = Array(list.prefix(30))
        }
        savePendingChallenges(list)
        lock.unlock()

        recordEvent(
            name: "PENDING_CHALLENGE_CREATED",
            details: "id=\(created.id.uuidString.prefix(8)) rule=\(ruleID) tokenRef=\(tokenRef) questions=\(resolvedQuestionCount) rev=\(rev)"
        )
        recordEvent(
            name: "PENDING_CHALLENGE_SAVED",
            details: "id=\(created.id.uuidString.prefix(8)) rule=\(ruleID) tokenRef=\(tokenRef) status=\(created.challengeStatus.rawValue) mode=created"
        )
        return created
    }

    public func updatePendingChallengesQuestionCount(_ count: Int) {
        let clamped = Self.clampedShieldQuizQuestionCount(count)
        lock.lock(); defer { lock.unlock() }
        var list = pendingChallenges()
        var changed = false
        for idx in list.indices where list[idx].challengeStatus == .pending {
            if list[idx].requiredQuestionCount != clamped {
                list[idx].requiredQuestionCount = clamped
                changed = true
            }
        }
        if changed {
            savePendingChallenges(list)
        }
    }

    public func updateChallengeStatus(id: UUID, status: PendingChallengeStatus) {
        lock.lock(); defer { lock.unlock() }
        var list = pendingChallenges()
        guard let idx = list.firstIndex(where: { $0.id == id }) else { return }
        list[idx].challengeStatus = status
        savePendingChallenges(list)
    }

    public func cancelAllPendingChallenges(reason: String) {
        lock.lock()
        var list = pendingChallenges()
        var changed = false
        for idx in list.indices where list[idx].challengeStatus == .pending || list[idx].challengeStatus == .inProgress {
            list[idx].challengeStatus = .cancelled
            changed = true
        }
        if changed {
            savePendingChallenges(list)
        }
        lock.unlock()
    }

    // MARK: - Per-Rule Active Unlock Window & Warning Deduplication (V10.0 §4 & §7)
    public func setRuleUnlockWindow(ruleID: String, durationSeconds: Int) {
        let key = ruleID.lowercased()
        var map = (defaults?.dictionary(forKey: "rule_unlock_until") as? [String: Double]) ?? [:]
        map[key] = Date().addingTimeInterval(Double(durationSeconds)).timeIntervalSince1970
        defaults?.set(map, forKey: "rule_unlock_until")

        var revMap = (defaults?.dictionary(forKey: "rule_unlock_revision") as? [String: Int]) ?? [:]
        revMap[key] = appliedRevision
        defaults?.set(revMap, forKey: "rule_unlock_revision")
        clearWarningCycle(ruleID: key)
    }

    public func clearRuleUnlockWindow(ruleID: String) {
        let key = ruleID.lowercased()
        var map = (defaults?.dictionary(forKey: "rule_unlock_until") as? [String: Double]) ?? [:]
        map.removeValue(forKey: key)
        defaults?.set(map, forKey: "rule_unlock_until")

        var revMap = (defaults?.dictionary(forKey: "rule_unlock_revision") as? [String: Int]) ?? [:]
        revMap.removeValue(forKey: key)
        defaults?.set(revMap, forKey: "rule_unlock_revision")
    }

    public func clearAllRuleUnlockWindows() {
        defaults?.removeObject(forKey: "rule_unlock_until")
        defaults?.removeObject(forKey: "rule_unlock_revision")
        clearWarningCycle(ruleID: nil)
    }

    public func isRuleCurrentlyUnlocked(ruleID: String, now: Date = Date()) -> Bool {
        let key = ruleID.lowercased()
        let map = (defaults?.dictionary(forKey: "rule_unlock_until") as? [String: Double]) ?? [:]
        guard let ts = map[key], now.timeIntervalSince1970 < ts else { return false }
        let revMap = (defaults?.dictionary(forKey: "rule_unlock_revision") as? [String: Int]) ?? [:]
        guard let savedRev = revMap[key], savedRev == appliedRevision else {
            return false
        }
        return true
    }

    public func hasSentWarningForCurrentCycle(ruleID: String, event: String) -> Bool {
        let key = "\(ruleID.lowercased())|\(event)|rev=\(appliedRevision)"
        let sent = defaults?.stringArray(forKey: "sent_warning_cycle_keys") ?? []
        return sent.contains(key)
    }

    public func markWarningSentForCurrentCycle(ruleID: String, event: String) {
        let key = "\(ruleID.lowercased())|\(event)|rev=\(appliedRevision)"
        var sent = defaults?.stringArray(forKey: "sent_warning_cycle_keys") ?? []
        if !sent.contains(key) {
            sent.append(key)
            defaults?.set(sent, forKey: "sent_warning_cycle_keys")
        }
    }

    public func clearWarningCycle(ruleID: String? = nil) {
        guard let ruleID else {
            defaults?.removeObject(forKey: "sent_warning_cycle_keys")
            return
        }
        let prefix = "\(ruleID.lowercased())|"
        let sent = defaults?.stringArray(forKey: "sent_warning_cycle_keys") ?? []
        let filtered = sent.filter { !$0.hasPrefix(prefix) }
        defaults?.set(filtered, forKey: "sent_warning_cycle_keys")
    }

    public func shouldSkipWarningBecauseQuizActive(ruleID: String) -> Bool {
        let key = ruleID.lowercased()
        return activePendingChallenges().contains { $0.appLimitRuleID.lowercased() == key }
    }

    // MARK: - Diagnostics log + counters
    public func recordEvent(name: String, details: String = "") {
        lock.lock(); defer { lock.unlock() }
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let logEntry = "[\(timestamp)] \(name): \(details)"
        var logs = defaults?.stringArray(forKey: "diagnostic_logs") ?? []
        logs.insert(logEntry, at: 0)
        if logs.count > Self.maxLogEntries { logs = Array(logs.prefix(Self.maxLogEntries)) }
        defaults?.set(logs, forKey: "diagnostic_logs")
        defaults?.set(Date(), forKey: "last_event_time_\(name)")
        let counterKey = "counter_\(name)"
        defaults?.set((defaults?.integer(forKey: counterKey) ?? 0) + 1, forKey: counterKey)
    }

    public func counter(_ name: String) -> Int {
        defaults?.integer(forKey: "counter_\(name)") ?? 0
    }

    public func getDiagnosticLogs() -> [String] {
        defaults?.stringArray(forKey: "diagnostic_logs") ?? []
    }

    public func getLastEventTime(name: String) -> Date? {
        defaults?.object(forKey: "last_event_time_\(name)") as? Date
    }

    public func string(_ key: String) -> String? { defaults?.string(forKey: key) }
    public func date(_ key: String) -> Date? { defaults?.object(forKey: key) as? Date }
    public func integer(_ key: String) -> Int { defaults?.integer(forKey: key) ?? 0 }

    // MARK: - Applied monitoring configuration (main app ghi)
    public var appliedFingerprint: String? { defaults?.string(forKey: "applied_fingerprint") }
    public var appliedRevision: Int { defaults?.integer(forKey: "applied_revision") ?? 0 }
    public var appliedAt: Date? { date("applied_at") }
    public var lastStartResult: String? { defaults?.string(forKey: "last_start_result") }
    public var lastMonitoringError: String? { defaults?.string(forKey: "last_monitoring_error") }
    public var lastMonitoringUpdate: Date? { date("last_monitoring_update") }
    public var desiredRevision: Int { defaults?.integer(forKey: "desired_revision") ?? 0 }

    public func markApplied(fingerprint: String, revision: Int, ruleCount: Int, thresholdSummary: String) {
        let now = Date()
        defaults?.set(fingerprint, forKey: "applied_fingerprint")
        defaults?.set(revision, forKey: "applied_revision")
        defaults?.set(now, forKey: "applied_at")
        defaults?.set("SUCCESS", forKey: "last_start_result")
        defaults?.removeObject(forKey: "last_monitoring_error")
        defaults?.set(now, forKey: "last_monitoring_update")
        defaults?.set(ruleCount, forKey: "last_monitoring_target_count")
        defaults?.set(thresholdSummary, forKey: "last_monitoring_threshold_summary")
        defaults?.set(now, forKey: "last_monitoring_start_at")
    }

    public func markStartFailed(error: String) {
        defaults?.removeObject(forKey: "applied_fingerprint")
        defaults?.set("FAILED", forKey: "last_start_result")
        defaults?.set(error, forKey: "last_monitoring_error")
        defaults?.set(Date(), forKey: "last_monitoring_update")
    }

    public func markStopped() {
        defaults?.removeObject(forKey: "applied_fingerprint")
        defaults?.set("STOPPED", forKey: "last_start_result")
        defaults?.set(Date(), forKey: "last_monitoring_update")
    }

    public func bumpDesiredRevision() -> Int {
        let next = desiredRevision + 1
        defaults?.set(next, forKey: "desired_revision")
        return next
    }

    public func setLastMonitoringStart(count: Int, minutes: Int) {
        defaults?.set(Date(), forKey: "last_monitoring_start_at")
        defaults?.set(count, forKey: "last_monitoring_target_count")
        defaults?.set(minutes, forKey: "last_monitoring_minutes")
        recordEvent(name: "START_MONITORING", details: "Targets: \(count), Limit: \(minutes)m")
    }

    // MARK: - Pre-Warning Configuration & Callback (V9.0 §3)
    /// Cho phép người dùng bật/tắt cảnh báo sắp hết thời gian (mặc định: true)
    public var isPreWarningEnabled: Bool {
        get {
            guard defaults?.object(forKey: "pre_warning_enabled") != nil else { return true }
            return defaults?.bool(forKey: "pre_warning_enabled") ?? true
        }
        set {
            defaults?.set(newValue, forKey: "pre_warning_enabled")
        }
    }

    /// Khoảng thời gian cảnh báo trước khi đạt ngưỡng (mặc định: 60 giây = 1 phút)
    public var preWarningLeadSeconds: Int {
        get {
            let val = defaults?.integer(forKey: "pre_warning_lead_seconds") ?? 0
            return val > 0 ? val : 60
        }
        set {
            defaults?.set(max(15, newValue), forKey: "pre_warning_lead_seconds")
        }
    }

    /// Tính khoảng thời gian cảnh báo thực tế cho một giới hạn (`limitSeconds`):
    /// - Nếu cảnh báo tắt hoặc giới hạn < 30 giây: trả về nil (bỏ cảnh báo).
    /// - Nếu giới hạn > khoảng cảnh báo cấu hình: dùng đúng `preWarningLeadSeconds` (ví dụ 5 phút giới hạn -> cảnh báo trước 1 phút).
    /// - Nếu giới hạn <= khoảng cảnh báo cấu hình (ví dụ giới hạn 1 phút = 60s, cảnh báo 1 phút = 60s): tự động điều chỉnh xuống `limitSeconds / 2` (30 giây) để cảnh báo vẫn phát trước khi khóa (§3).
    public func effectiveWarningSeconds(forLimitSeconds limitSeconds: Int) -> Int? {
        guard isPreWarningEnabled, limitSeconds >= 30 else { return nil }
        let desiredLead = preWarningLeadSeconds
        if limitSeconds > desiredLead {
            return desiredLead
        }
        let adjusted = max(15, limitSeconds / 2)
        return adjusted < limitSeconds ? adjusted : nil
    }

    public func recordWarningCallback(activity: String, event: String, matchedRuleID: String?, leadSeconds: Int) {
        let now = Date()
        defaults?.set(now, forKey: "last_warning_reached_at")
        defaults?.set(activity, forKey: "last_warning_activity")
        defaults?.set(event, forKey: "last_warning_event_name")
        defaults?.set(matchedRuleID ?? "none", forKey: "last_warning_rule_id")
        defaults?.set(leadSeconds, forKey: "last_warning_lead_seconds")
        recordEvent(
            name: "WARNING_REACHED",
            details: "activity=\(activity) event=\(event) rule=\(matchedRuleID ?? "none") lead=\(leadSeconds)s"
        )
    }

    public func recordWarningNotificationRequested(appName: String, leadSeconds: Int, body: String) {
        defaults?.set(Date(), forKey: "last_warning_notification_at")
        defaults?.set(body, forKey: "last_warning_notification_body")
        recordEvent(
            name: "WARNING_NOTIFICATION_REQUESTED",
            details: "app=\(appName) lead=\(leadSeconds)s"
        )
    }

    // MARK: - Threshold callback (extension ghi)
    public func recordThresholdCallback(activity: String, event: String, matchedRuleID: String?, error: String?, isNextThreshold: Bool = false) {
        let now = Date()
        defaults?.set(now, forKey: "last_threshold_reached_at")
        defaults?.set(activity, forKey: "last_threshold_activity")
        defaults?.set(event, forKey: "last_threshold_event_name")
        defaults?.set(matchedRuleID ?? "none", forKey: "last_threshold_rule_id")
        if let error {
            defaults?.set(error, forKey: "last_threshold_error")
        } else {
            defaults?.removeObject(forKey: "last_threshold_error")
        }
        recordEvent(
            name: "THRESHOLD_REACHED",
            details: "activity=\(activity) event=\(event) rule=\(matchedRuleID ?? "none")\(error.map { " error=\($0)" } ?? "")"
        )
        if isNextThreshold {
            recordEvent(
                name: "NEXT_THRESHOLD_REACHED",
                details: "activity=\(activity) event=\(event) rule=\(matchedRuleID ?? "none")"
            )
        }
    }

    /// Tương thích ngược (unit test cũ)
    public func setLastThresholdReached(eventName: String) {
        recordThresholdCallback(activity: "unknown", event: eventName, matchedRuleID: nil, error: nil)
    }

    // MARK: - Shield (extension / app ghi)
    public func recordShieldApplied(
        requestedCount: Int,
        totalShielded: Int,
        command: String,
        storeName: String,
        isReapplied: Bool = false
    ) {
        let now = Date()
        defaults?.set(now, forKey: "last_shield_applied_at")
        defaults?.set(requestedCount, forKey: "last_shield_target_count")
        defaults?.set(totalShielded, forKey: "last_shield_total_count")
        defaults?.set(command, forKey: "last_shield_command")
        defaults?.set(storeName, forKey: "last_shield_store")
        defaults?.removeObject(forKey: "last_shield_error")
        recordEvent(name: "SHIELD_APPLIED", details: "requested=\(requestedCount) total=\(totalShielded) store=\(storeName)")
        if isReapplied {
            recordEvent(name: "SHIELD_REAPPLIED", details: "requested=\(requestedCount) total=\(totalShielded) store=\(storeName)")
        }
    }

    public func recordShieldError(_ error: String) {
        defaults?.set(error, forKey: "last_shield_error")
        recordEvent(name: "SHIELD_ERROR", details: error)
    }

    public func recordShieldRemoved(reason: String, remainingCount: Int = 0, storeName: String = ScreenTimeConstants.mainShieldStoreRawName) {
        defaults?.set(Date(), forKey: "last_shield_cleared_at")
        defaults?.set(reason, forKey: "last_shield_cleared_reason")
        defaults?.set(remainingCount, forKey: "last_shield_total_count")
        recordEvent(name: "SHIELD_REMOVED", details: "reason=\(reason) remaining=\(remainingCount) store=\(storeName)")
    }

    /// Tương thích ngược (unit test cũ)
    public func setLastShieldApplied(count: Int) {
        recordShieldApplied(requestedCount: count, totalShielded: count, command: "legacy", storeName: ScreenTimeConstants.mainShieldStoreRawName)
    }

    public func setLastUnlockGranted(seconds: Int) {
        defaults?.set(Date(), forKey: "last_unlock_granted_at")
        defaults?.set(seconds, forKey: "last_unlock_duration_seconds")
        recordEvent(name: "UNLOCK_GRANTED", details: "Duration: \(seconds)s (\(seconds/60)m)")
    }

    public func clearAllDiagnostics() {
        lock.lock(); defer { lock.unlock() }
        defaults?.removeObject(forKey: "diagnostic_logs")
        for name in Self.trackedCounters {
            defaults?.removeObject(forKey: "counter_\(name)")
        }
    }

    // MARK: - Emergency Exit Persistence & Auto-Re-Shield

    private enum EmergencyStorageKeys {
        static let remainingCount = "emergency_remaining_count"
        static let lastUsedAt = "emergency_last_used_at"
        static let activeExpiresAt = "emergency_active_expires_at"
        static let suspendedChallengesData = "emergency_suspended_challenges_data"
        static let suspendedTokensData = "emergency_suspended_tokens_data"
    }

    public func loadEmergencyState() -> (remainingCount: Int?, lastUsedAt: Date?, activeExpiresAt: Date?) {
        lock.lock(); defer { lock.unlock() }
        let remaining = defaults?.object(forKey: EmergencyStorageKeys.remainingCount) != nil
            ? defaults?.integer(forKey: EmergencyStorageKeys.remainingCount)
            : nil
        let lastUsedAt = defaults?.object(forKey: EmergencyStorageKeys.lastUsedAt) as? Date
        let activeExpiresAt = defaults?.object(forKey: EmergencyStorageKeys.activeExpiresAt) as? Date
        return (remaining, lastUsedAt, activeExpiresAt)
    }

    public func saveEmergencyState(remainingCount: Int, lastUsedAt: Date?, activeExpiresAt: Date?) {
        lock.lock(); defer { lock.unlock() }
        defaults?.set(remainingCount, forKey: EmergencyStorageKeys.remainingCount)
        if let lastUsedAt {
            defaults?.set(lastUsedAt, forKey: EmergencyStorageKeys.lastUsedAt)
        } else {
            defaults?.removeObject(forKey: EmergencyStorageKeys.lastUsedAt)
        }
        if let activeExpiresAt {
            defaults?.set(activeExpiresAt, forKey: EmergencyStorageKeys.activeExpiresAt)
        } else {
            defaults?.removeObject(forKey: EmergencyStorageKeys.activeExpiresAt)
        }
    }

    public func saveEmergencySuspendedState(tokensData: [Data], challenges: [PendingVocabularyChallenge]) {
        lock.lock(); defer { lock.unlock() }
        defaults?.set(tokensData, forKey: EmergencyStorageKeys.suspendedTokensData)
        if let encoded = try? JSONEncoder().encode(challenges) {
            defaults?.set(encoded, forKey: EmergencyStorageKeys.suspendedChallengesData)
        } else {
            defaults?.removeObject(forKey: EmergencyStorageKeys.suspendedChallengesData)
        }
    }

    public func clearEmergencySuspendedState() {
        lock.lock(); defer { lock.unlock() }
        defaults?.removeObject(forKey: EmergencyStorageKeys.suspendedTokensData)
        defaults?.removeObject(forKey: EmergencyStorageKeys.suspendedChallengesData)
    }

    @discardableResult
    public func reapplyShieldsAfterEmergencyIfNeeded(trigger: String, now: Date = Date()) -> Int {
        lock.lock()
        let savedTokensData = defaults?.array(forKey: EmergencyStorageKeys.suspendedTokensData) as? [Data] ?? []
        let savedChallenges: [PendingVocabularyChallenge]
        if let data = defaults?.data(forKey: EmergencyStorageKeys.suspendedChallengesData),
           let decoded = try? JSONDecoder().decode([PendingVocabularyChallenge].self, from: data) {
            savedChallenges = decoded
        } else {
            savedChallenges = []
        }
        let storedExpiresAt = defaults?.object(forKey: EmergencyStorageKeys.activeExpiresAt) as? Date
        let hasSuspendedPayload = !savedTokensData.isEmpty || !savedChallenges.isEmpty || storedExpiresAt != nil
        guard hasSuspendedPayload else {
            lock.unlock()
            return 0
        }
        defaults?.removeObject(forKey: EmergencyStorageKeys.activeExpiresAt)
        defaults?.removeObject(forKey: EmergencyStorageKeys.suspendedTokensData)
        defaults?.removeObject(forKey: EmergencyStorageKeys.suspendedChallengesData)
        lock.unlock()

        var restoredChallengesCount = 0
        var restoredRuleIDs = Set<String>()
        for item in savedChallenges {
            restoredRuleIDs.insert(item.appLimitRuleID)
            _ = upsertPendingChallenge(
                ruleID: item.appLimitRuleID,
                tokenData: item.tokenData,
                appDisplayName: item.appDisplayName,
                monitoringEventID: item.monitoringEventID,
                requiredQuestionCount: item.requiredQuestionCount,
                rewardDurationSeconds: item.rewardDurationSeconds
            )
            restoredChallengesCount += 1
        }

        let tokenFallbackSource = savedTokensData.isEmpty ? getActiveApplicationTokensData() : savedTokensData
        for tokenData in tokenFallbackSource where !tokenData.isEmpty {
            if let matched = findTarget(forTokenData: tokenData), !restoredRuleIDs.contains(matched.target.ruleID) {
                restoredRuleIDs.insert(matched.target.ruleID)
                _ = upsertPendingChallenge(
                    ruleID: matched.target.ruleID,
                    tokenData: tokenData,
                    appDisplayName: matched.target.appDisplayName,
                    monitoringEventID: matched.eventName,
                    rewardDurationSeconds: matched.target.rewardSeconds
                )
                restoredChallengesCount += 1
            }
        }

        var restoredShieldCount = 0
        #if canImport(ManagedSettings)
        let decodedTokens = Set(tokenFallbackSource.compactMap {
            try? PropertyListDecoder().decode(ApplicationToken.self, from: $0)
        })
        if !decodedTokens.isEmpty {
            let store = managedSettingsStore
            var shielded = store.shield.applications ?? Set<ApplicationToken>()
            shielded.formUnion(decodedTokens)
            store.shield.applications = shielded
            restoredShieldCount = decodedTokens.count
            recordShieldApplied(
                requestedCount: decodedTokens.count,
                totalShielded: shielded.count,
                command: "EmergencyExitExpired(\(trigger)): \(shielded.count) token(s)",
                storeName: ScreenTimeConstants.mainShieldStoreRawName,
                isReapplied: true
            )
        }
        #endif

        recordEvent(
            name: "EMERGENCY_EXIT_EXPIRED_REAPPLIED",
            details: "trigger=\(trigger) challenges=\(restoredChallengesCount) shields=\(restoredShieldCount) at=\(Int(now.timeIntervalSince1970))"
        )
        return max(restoredChallengesCount, restoredShieldCount)
    }
}

// MARK: - V42.0 Scrollingo Brand Icon Renderer for Notifications & Shield Extensions

/// Bộ vẽ biểu tượng Mèo Cam Scrollingo (nền xanh Prep Blue Cobalt `#2563EB → #164EC9`, mèo cam mật ong mắt long lanh)
/// dùng chung cho cả Main App, Thông báo cục bộ (`UNNotificationAttachment`) và 3 Screen Time App Extensions.
public enum ScrollingoBrandIconRenderer {
    #if canImport(UIKit)
    public static func makeOrangeCatLogoImage(
        size: CGSize = CGSize(width: 128, height: 128),
        cornerRadius: CGFloat? = nil
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 2.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let resolvedRadius = cornerRadius ?? (min(size.width, size.height) * 0.24)

        return renderer.image { rendererCtx in
            let cg = rendererCtx.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let clipPath = UIBezierPath(roundedRect: rect, cornerRadius: resolvedRadius)
            clipPath.addClip()

            let s = min(size.width, size.height) / 1024.0
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * s, y: y * s)
            }
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
            }

            let colorSpace = CGColorSpaceCreateDeviceRGB()

            // 1. Nền xanh Prep Blue Cobalt (#2563EB -> #164EC9)
            if let bgGrad = CGGradient(
                colorsSpace: colorSpace,
                colors: [
                    UIColor(red: 0x25 / 255.0, green: 0x63 / 255.0, blue: 0xEB / 255.0, alpha: 1).cgColor,
                    UIColor(red: 0x16 / 255.0, green: 0x4E / 255.0, blue: 0xC9 / 255.0, alpha: 1).cgColor
                ] as CFArray,
                locations: [0.0, 1.0]
            ) {
                cg.drawLinearGradient(bgGrad, start: p(512, 0), end: p(512, 1024), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }

            // 2. Đầu và tai mèo cam mật ong (#FFB55A -> #FF9332 -> #F2791D)
            let head = UIBezierPath()
            head.move(to: p(-40, 1060))
            head.addLine(to: p(-40, 500))
            head.addCurve(to: p(192, 122), controlPoint1: p(-4, 342), controlPoint2: p(92, 154))
            head.addCurve(to: p(382, 214), controlPoint1: p(254, 98), controlPoint2: p(320, 158))
            head.addQuadCurve(to: p(642, 214), controlPoint: p(512, 174))
            head.addCurve(to: p(832, 122), controlPoint1: p(704, 158), controlPoint2: p(770, 98))
            head.addCurve(to: p(1064, 500), controlPoint1: p(932, 154), controlPoint2: p(1028, 342))
            head.addLine(to: p(1064, 1060))
            head.close()

            cg.saveGState()
            head.addClip()
            if let furGrad = CGGradient(
                colorsSpace: colorSpace,
                colors: [
                    UIColor(red: 0xFF / 255.0, green: 0xB5 / 255.0, blue: 0x5A / 255.0, alpha: 1).cgColor,
                    UIColor(red: 0xFF / 255.0, green: 0x93 / 255.0, blue: 0x32 / 255.0, alpha: 1).cgColor,
                    UIColor(red: 0xF2 / 255.0, green: 0x79 / 255.0, blue: 0x1D / 255.0, alpha: 1).cgColor
                ] as CFArray,
                locations: [0.0, 0.55, 1.0]
            ) {
                cg.drawLinearGradient(furGrad, start: p(512, 112), end: p(512, 820), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }

            // Lòng tai đào phấn
            let leftEar = UIBezierPath()
            leftEar.move(to: p(204, 196))
            leftEar.addCurve(to: p(312, 274), controlPoint1: p(234, 186), controlPoint2: p(288, 228))
            leftEar.addCurve(to: p(170, 368), controlPoint1: p(322, 320), controlPoint2: p(224, 390))
            leftEar.addCurve(to: p(204, 196), controlPoint1: p(142, 344), controlPoint2: p(164, 216))
            leftEar.close()

            let rightEar = UIBezierPath()
            rightEar.move(to: p(820, 196))
            rightEar.addCurve(to: p(712, 274), controlPoint1: p(790, 186), controlPoint2: p(736, 228))
            rightEar.addCurve(to: p(854, 368), controlPoint1: p(702, 320), controlPoint2: p(800, 390))
            rightEar.addCurve(to: p(820, 196), controlPoint1: p(882, 344), controlPoint2: p(860, 216))
            rightEar.close()

            UIColor(red: 0xFF / 255.0, green: 0xD6 / 255.0, blue: 0xBE / 255.0, alpha: 1).setFill()
            leftEar.fill()
            rightEar.fill()

            // Vùng má/mõm kem
            let creamFur = UIBezierPath()
            creamFur.move(to: p(-40, 742))
            creamFur.addCurve(to: p(340, 632), controlPoint1: p(80, 696), controlPoint2: p(210, 640))
            creamFur.addCurve(to: p(512, 598), controlPoint1: p(410, 626), controlPoint2: p(456, 598))
            creamFur.addCurve(to: p(684, 632), controlPoint1: p(568, 598), controlPoint2: p(614, 626))
            creamFur.addCurve(to: p(1064, 742), controlPoint1: p(814, 640), controlPoint2: p(944, 696))
            creamFur.addLine(to: p(1064, 1060))
            creamFur.addLine(to: p(-40, 1060))
            creamFur.close()
            UIColor(red: 0xFF / 255.0, green: 0xF9 / 255.0, blue: 0xF2 / 255.0, alpha: 1).setFill()
            creamFur.fill()
            cg.restoreGState()

            // Má hồng
            UIColor(red: 1.0, green: 0x6B / 255.0, blue: 0x78 / 255.0, alpha: 0.28).setFill()
            UIBezierPath(ovalIn: r(204, 590, 96, 44)).fill()
            UIBezierPath(ovalIn: r(724, 590, 96, 44)).fill()

            // Đôi mắt oval xanh tím sâu long lanh
            let eyeW: CGFloat = 132
            let eyeH: CGFloat = 148
            let eyeCY: CGFloat = 524
            for cx in [CGFloat(328), CGFloat(696)] {
                let eyePath = UIBezierPath(ovalIn: r(cx - eyeW / 2, eyeCY - eyeH / 2, eyeW, eyeH))
                UIColor(red: 0x1D / 255.0, green: 0x20 / 255.0, blue: 0x36 / 255.0, alpha: 1).setFill()
                eyePath.fill()
                UIColor.white.setFill()
                UIBezierPath(ovalIn: r(cx - 40, eyeCY - 50, 46, 50)).fill()
                UIBezierPath(ovalIn: r(cx + 16, eyeCY + 16, 18, 18)).fill()
            }

            // Mũi mèo nâu ấm & nụ cười :3
            UIColor(red: 0x7A / 255.0, green: 0x3B / 255.0, blue: 0x2E / 255.0, alpha: 1).setFill()
            UIBezierPath(ovalIn: r(468, 628, 88, 58)).fill()

            let smile = UIBezierPath()
            smile.move(to: p(512, 684))
            smile.addLine(to: p(512, 726))
            smile.move(to: p(424, 734))
            smile.addQuadCurve(to: p(512, 726), controlPoint: p(468, 778))
            smile.addQuadCurve(to: p(600, 734), controlPoint: p(556, 778))
            smile.lineWidth = max(1.2, 16 * s)
            smile.lineCapStyle = .round
            smile.lineJoinStyle = .round
            UIColor(red: 0x52 / 255.0, green: 0x28 / 255.0, blue: 0x1E / 255.0, alpha: 1).setStroke()
            smile.stroke()
        }
    }

    /// Ghi file PNG logo Mèo Cam Scrollingo mới vào thư mục tạm để đính kèm vào `UNMutableNotificationContent`.
    public static func makeNotificationLogoFileURL(uniqueSuffix: String = UUID().uuidString) -> URL? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ScrollingoNotificationIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let masterURL = dir.appendingPathComponent("scrollingo_cat_logo_v42_master.png")
        if !FileManager.default.fileExists(atPath: masterURL.path) {
            let img = makeOrangeCatLogoImage(size: CGSize(width: 128, height: 128), cornerRadius: 30)
            guard let pngData = img.pngData() else { return nil }
            try? pngData.write(to: masterURL, options: .atomic)
        }
        // UNNotificationAttachment moves the file URL when attaching, so create a per-attachment copy
        let copyURL = dir.appendingPathComponent("scrollingo_logo_\(uniqueSuffix).png")
        try? FileManager.default.removeItem(at: copyURL)
        do {
            try FileManager.default.copyItem(at: masterURL, to: copyURL)
            return copyURL
        } catch {
            return nil
        }
    }
    #endif

    #if canImport(UIKit) && canImport(UserNotifications)
    /// Đính kèm thumbnail logo Mèo Cam Scrollingo vào nội dung thông báo để luôn hiển thị nhận diện thương hiệu mới.
    public static func attachNotificationLogoIfPossible(
        to content: UNMutableNotificationContent,
        identifierPrefix: String = "scrollingo_logo"
    ) {
        let suffix = "\(identifierPrefix)_\(UUID().uuidString.prefix(8))"
        guard let fileURL = makeNotificationLogoFileURL(uniqueSuffix: suffix),
              let attachment = try? UNNotificationAttachment(identifier: suffix, url: fileURL, options: nil) else {
            return
        }
        content.attachments = [attachment]
    }
    #endif
}
