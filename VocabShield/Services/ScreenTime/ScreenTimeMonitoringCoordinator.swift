import Foundation
import Combine
import FamilyControls
import DeviceActivity
import ManagedSettings
import SwiftData

// MARK: - Desired configuration

/// Đầu vào thuần (không phụ thuộc SwiftData) cho một rule giới hạn.
public struct MonitoringRuleInput: Sendable, Equatable {
    public let ruleID: UUID
    public let tokenData: Data
    public let thresholdSeconds: Int
    public let rewardSeconds: Int
    public let appDisplayName: String
    public let isEnabled: Bool

    public init(
        ruleID: UUID,
        tokenData: Data,
        thresholdSeconds: Int,
        rewardSeconds: Int = 2400,
        appDisplayName: String = "Ứng dụng được bảo vệ",
        isEnabled: Bool
    ) {
        self.ruleID = ruleID
        self.tokenData = tokenData
        self.thresholdSeconds = thresholdSeconds
        self.rewardSeconds = rewardSeconds
        self.appDisplayName = appDisplayName
        self.isEnabled = isEnabled
    }
}

public struct MonitoringEventSpec: Sendable, Equatable {
    public let eventName: String
    public let ruleID: String
    public let tokenData: Data
    public let thresholdSeconds: Int
    public let rewardSeconds: Int
    public let appDisplayName: String
}

/// Cấu hình DeviceActivity mong muốn. Fingerprint ổn định: các event được sắp xếp theo tên,
/// token chỉ xuất hiện dưới dạng SHA-256 rút gọn (không log token thô).
public struct MonitoringConfiguration: Sendable, Equatable {
    public static let activityName = ScreenTimeConstants.limitActivityRawName
    public static let scheduleDescription = "00:00 → 23:59, lặp hằng ngày"
    /// false: chỉ tính thời gian dùng ứng dụng SAU khi đăng ký (xem giải thích trong báo cáo / Diagnostics).
    public static let includesPastActivity = false
    public static let minThresholdSeconds = 60
    public static let maxThresholdSeconds = 4 * 60 * 60
    public static let schemaVersion = "v3"

    public let events: [MonitoringEventSpec]
    /// Khoảng cảnh báo trước khi đạt ngưỡng (`DeviceActivitySchedule.warningTime` — V9.0 §3)
    public let warningLeadSeconds: Int?

    public var isEmpty: Bool { events.isEmpty }
    public var ruleIDs: [String] { events.map(\.ruleID) }

    public var canonicalDescription: String {
        let eventPart = events.map {
            "\($0.eventName)|tok=\(SharedScreenTimeStore.shortHash($0.tokenData))|t=\($0.thresholdSeconds)"
        }.joined(separator: ";")
        let warnPart = warningLeadSeconds.map { "\($0)s" } ?? "off"
        return "\(Self.schemaVersion)#\(Self.activityName)#\(Self.scheduleDescription)#past=\(Self.includesPastActivity)#warn=\(warnPart)#\(eventPart)"
    }

    public var fingerprint: String { SharedScreenTimeStore.shortHash(canonicalDescription) }

    public static func eventName(for ruleID: UUID) -> String {
        ScreenTimeConstants.limitEventPrefix + ruleID.uuidString.lowercased()
    }

    public static func isValidThreshold(_ seconds: Int) -> Bool {
        seconds >= minThresholdSeconds && seconds <= maxThresholdSeconds
    }

    /// Một rule chỉ được giám sát khi: đang bật, có token thật, ngưỡng hợp lệ.
    /// (Quyền FamilyControls được kiểm tra riêng trong coordinator.)
    public static func isMonitorable(_ input: MonitoringRuleInput) -> Bool {
        input.isEnabled && !input.tokenData.isEmpty && isValidThreshold(input.thresholdSeconds)
    }

    public static func make(
        from inputs: [MonitoringRuleInput],
        store: SharedScreenTimeStore = .shared
    ) -> MonitoringConfiguration {
        var seenTokens = Set<Data>()
        var specs: [MonitoringEventSpec] = []
        for input in inputs where isMonitorable(input) {
            guard seenTokens.insert(input.tokenData).inserted else { continue }
            specs.append(MonitoringEventSpec(
                eventName: eventName(for: input.ruleID),
                ruleID: input.ruleID.uuidString.lowercased(),
                tokenData: input.tokenData,
                thresholdSeconds: input.thresholdSeconds,
                rewardSeconds: max(60, input.rewardSeconds),
                appDisplayName: input.appDisplayName
            ))
        }
        specs.sort { $0.eventName < $1.eventName }
        let minThreshold = specs.map(\.thresholdSeconds).min()
        let effectiveWarning = minThreshold.flatMap { store.effectiveWarningSeconds(forLimitSeconds: $0) }
        return MonitoringConfiguration(events: specs, warningLeadSeconds: effectiveWarning)
    }
}

// MARK: - Backend (cho phép inject trong unit test)

public protocol MonitoringBackend: AnyObject {
    var isAuthorized: Bool { get }
    func registeredActivityNames() -> Set<String>
    func startLimitMonitoring(_ configuration: MonitoringConfiguration) throws
    func startRewardMonitoring(seconds: Int, tokensData: [Data], eventName: String, activityName: String) throws
    func startEmergencyMonitoring(durationSeconds: Int) throws
    func stopMonitoring(activities: [String])
}

public extension MonitoringBackend {
    func startRewardMonitoring(seconds: Int, tokensData: [Data], eventName: String) throws {
        try startRewardMonitoring(
            seconds: seconds,
            tokensData: tokensData,
            eventName: eventName,
            activityName: ScreenTimeConstants.rewardActivityRawName
        )
    }

    func startEmergencyMonitoring(durationSeconds: Int) throws {}
}

public enum MonitoringBackendError: LocalizedError {
    case noDecodableTokens
    case rewardWindowTooShort

    public var errorDescription: String? {
        switch self {
        case .noDecodableTokens: return "Không giải mã được ApplicationToken nào."
        case .rewardWindowTooShort: return "Khoảng lịch thưởng còn lại trong ngày quá ngắn (< 15 phút)."
        }
    }
}

public final class SystemMonitoringBackend: MonitoringBackend {
    private let center = DeviceActivityCenter()

    public init() {}

    public var isAuthorized: Bool {
        AuthorizationCenter.shared.authorizationStatus == .approved
    }

    public func registeredActivityNames() -> Set<String> {
        Set(center.activities.map(\.rawValue))
    }

    private static func thresholdComponents(_ seconds: Int) -> DateComponents {
        DateComponents(minute: seconds / 60, second: seconds % 60)
    }

    private static func makeEvent(tokens: Set<ApplicationToken>, seconds: Int) -> DeviceActivityEvent {
        if #available(iOS 17.4, *) {
            return DeviceActivityEvent(
                applications: tokens,
                threshold: thresholdComponents(seconds),
                includesPastActivity: MonitoringConfiguration.includesPastActivity
            )
        } else {
            return DeviceActivityEvent(applications: tokens, threshold: thresholdComponents(seconds))
        }
    }

    public func startLimitMonitoring(_ configuration: MonitoringConfiguration) throws {
        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        for spec in configuration.events {
            guard let token = try? PropertyListDecoder().decode(ApplicationToken.self, from: spec.tokenData) else { continue }
            events[DeviceActivityEvent.Name(spec.eventName)] = Self.makeEvent(tokens: [token], seconds: spec.thresholdSeconds)
        }
        guard !events.isEmpty else { throw MonitoringBackendError.noDecodableTokens }

        let warningComponents = configuration.warningLeadSeconds.map { Self.thresholdComponents($0) }
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true,
            warningTime: warningComponents
        )
        try center.startMonitoring(
            DeviceActivityName(MonitoringConfiguration.activityName),
            during: schedule,
            events: events
        )
    }

    public static func makeOneShotScheduleWindow(
        from now: Date,
        minimumDurationSeconds: Int,
        preferEndOfDayWhenSufficient: Bool,
        calendar: Calendar = .current
    ) -> (start: DateComponents, end: DateComponents) {
        let minWindow = max(15 * 60 + 30, minimumDurationSeconds)
        let startComponents = calendar.dateComponents([.hour, .minute, .second], from: now)
        if preferEndOfDayWhenSufficient,
           let endOfToday = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: now),
           endOfToday.timeIntervalSince(now) >= Double(minWindow) {
            return (startComponents, DateComponents(hour: 23, minute: 59, second: 59))
        }
        let cappedDuration = min(23 * 3600 + 45 * 60, minWindow)
        let endDate = now.addingTimeInterval(Double(cappedDuration))
        let endComponents = calendar.dateComponents([.hour, .minute, .second], from: endDate)
        return (startComponents, endComponents)
    }

    public func startRewardMonitoring(
        seconds: Int,
        tokensData: [Data],
        eventName: String,
        activityName: String = ScreenTimeConstants.rewardActivityRawName
    ) throws {
        let tokens = Set(tokensData.compactMap { try? PropertyListDecoder().decode(ApplicationToken.self, from: $0) })
        guard !tokens.isEmpty else { throw MonitoringBackendError.noDecodableTokens }

        let window = Self.makeOneShotScheduleWindow(
            from: Date(),
            minimumDurationSeconds: max(16 * 60, seconds + 120),
            preferEndOfDayWhenSufficient: true
        )
        let warningComponents = SharedScreenTimeStore.shared
            .effectiveWarningSeconds(forLimitSeconds: seconds)
            .map { Self.thresholdComponents($0) }
        let schedule = DeviceActivitySchedule(
            intervalStart: window.start,
            intervalEnd: window.end,
            repeats: false,
            warningTime: warningComponents
        )
        try center.startMonitoring(
            DeviceActivityName(activityName),
            during: schedule,
            events: [DeviceActivityEvent.Name(eventName): Self.makeEvent(tokens: tokens, seconds: seconds)]
        )
    }

    public func startEmergencyMonitoring(durationSeconds: Int) throws {
        center.stopMonitoring([DeviceActivityName(ScreenTimeConstants.emergencyActivityRawName)])
        let window = Self.makeOneShotScheduleWindow(
            from: Date(),
            minimumDurationSeconds: max(15 * 60 + 30, durationSeconds),
            preferEndOfDayWhenSufficient: false
        )
        let schedule = DeviceActivitySchedule(
            intervalStart: window.start,
            intervalEnd: window.end,
            repeats: false
        )
        try center.startMonitoring(
            DeviceActivityName(ScreenTimeConstants.emergencyActivityRawName),
            during: schedule,
            events: [:]
        )
    }

    public func stopMonitoring(activities: [String]) {
        center.stopMonitoring(activities.map { DeviceActivityName($0) })
    }
}

// MARK: - Outcome & reasons

public enum MonitoringSyncReason: String, Sendable {
    case appLaunch
    case ruleAdded
    case ruleRebound
    case ruleEdited
    case ruleToggled
    case ruleDeleted
    case authorizationChanged
    case manualRecovery
    case unitTest
}

public enum MonitoringSyncOutcome: Equatable, Sendable {
    case skippedUnchanged
    case skippedNoAuthorization
    case skippedNoValidRules
    case started(revision: Int)
    case stopped
    case failed(String)
    case busy
}

// MARK: - Coordinator

/// Bộ điều phối DUY NHẤT được phép gọi start/stopMonitoring cho activity giới hạn & mở khóa Quiz.
@MainActor
public final class ScreenTimeMonitoringCoordinator: ObservableObject {
    public static let shared = ScreenTimeMonitoringCoordinator()

    @Published public private(set) var isActivityRegistered: Bool = false
    @Published public private(set) var isRewardActivityRegistered: Bool = false
    @Published public private(set) var lastOutcome: MonitoringSyncOutcome?
    @Published public private(set) var desiredFingerprint: String?
    @Published public private(set) var isDebugShieldActive: Bool = false
    @Published public private(set) var lastDebugShieldMessage: String?

    /// Danh sách các yêu cầu làm bài từ vựng đang chờ (.pending / .inProgress) (§6)
    @Published public private(set) var pendingChallenges: [PendingVocabularyChallenge] = []
    /// Challenge đang được mở trong QuizView (sheet toàn cục hoặc từ màn hình chính/Limits)
    @Published public var activeQuizChallenge: PendingVocabularyChallenge?

    private let backend: MonitoringBackend
    private let store: SharedScreenTimeStore
    private var isSyncing = false

    public init(backend: MonitoringBackend = SystemMonitoringBackend(), store: SharedScreenTimeStore = .shared) {
        self.backend = backend
        self.store = store
        self.pendingChallenges = store.activePendingChallenges()
    }

    public var isAuthorized: Bool { backend.isAuthorized }

    /// Chỉ đọc trạng thái từ iOS — không bao giờ stop/start.
    public func refreshRegistrationStatus() {
        let names = backend.registeredActivityNames()
        isActivityRegistered = names.contains(MonitoringConfiguration.activityName)
        isRewardActivityRegistered = names.contains(where: { ScreenTimeConstants.isRewardActivity($0) })
    }

    /// Kiểm tra và đồng bộ các `PendingVocabularyChallenge` từ App Group + đối chiếu các ứng dụng đang bị Shield thực tế (§6.2).
    /// Hoạt động kể cả khi ShieldAction không thể mở Main App trực tiếp (fallback thủ công §5.3).
    public func refreshPendingChallenges(rules: [AppLimitRule] = [], autoPresentIfRequested: Bool = false) {
        _ = EmergencyExitManager.shared.checkValidity()
        #if canImport(ManagedSettings)
        let shieldedTokens = store.managedSettingsStore.shield.applications ?? Set<ApplicationToken>()
        if !shieldedTokens.isEmpty {
            let questionCount = store.shieldQuizQuestionCount
            for token in shieldedTokens {
                guard let tokenData = try? PropertyListEncoder().encode(token), !tokenData.isEmpty else { continue }
                if let matchedRule = rules.first(where: { $0.applicationTokenData == tokenData }) {
                    store.upsertPendingChallenge(
                        ruleID: matchedRule.id.uuidString.lowercased(),
                        tokenData: tokenData,
                        appDisplayName: matchedRule.appDisplayName,
                        monitoringEventID: MonitoringConfiguration.eventName(for: matchedRule.id),
                        requiredQuestionCount: questionCount,
                        rewardDurationSeconds: matchedRule.rewardDurationSeconds
                    )
                } else if let matchedTarget = store.findTarget(forTokenData: tokenData) {
                    store.upsertPendingChallenge(
                        ruleID: matchedTarget.target.ruleID,
                        tokenData: tokenData,
                        appDisplayName: matchedTarget.target.appDisplayName,
                        monitoringEventID: matchedTarget.eventName,
                        requiredQuestionCount: questionCount,
                        rewardDurationSeconds: matchedTarget.target.rewardSeconds
                    )
                } else {
                    let tokenRef = SharedScreenTimeStore.shortHash(tokenData)
                    store.upsertPendingChallenge(
                        ruleID: "token-\(tokenRef)",
                        tokenData: tokenData,
                        appDisplayName: "Ứng dụng đang bị giới hạn",
                        monitoringEventID: "shield.detected.\(tokenRef)",
                        requiredQuestionCount: questionCount,
                        rewardDurationSeconds: 2400
                    )
                }
            }
        }
        #endif

        let active = store.activePendingChallenges()
        let previousIDs = Set(pendingChallenges.map(\.id))
        let currentIDs = Set(active.map(\.id))
        pendingChallenges = active

        if !active.isEmpty && previousIDs != currentIDs {
            let ruleList = active.map(\.appLimitRuleID).joined(separator: ",")
            store.recordEvent(
                name: "PENDING_CHALLENGE_FOUND",
                details: "count=\(active.count) rules=\(ruleList)"
            )
            store.recordEvent(
                name: "MAIN_APP_CHALLENGE_DETECTED",
                details: "count=\(active.count) rules=\(ruleList)"
            )
        }

        if autoPresentIfRequested, activeQuizChallenge == nil {
            if let pressedChallenge = active.first(where: { $0.primaryButtonPressedAt != nil }) ?? active.first {
                store.updateChallengeStatus(id: pressedChallenge.id, status: .inProgress)
                store.recordEvent(
                    name: "QUIZ_PRESENTED",
                    details: "challenge=\(pressedChallenge.id.uuidString.prefix(8)) rule=\(pressedChallenge.appLimitRuleID)"
                )
                store.recordEvent(
                    name: "QUIZ_AUTO_OPENED",
                    details: "challenge=\(pressedChallenge.id.uuidString.prefix(8)) rule=\(pressedChallenge.appLimitRuleID) app=\(pressedChallenge.appDisplayName)"
                )
                activeQuizChallenge = pressedChallenge
            }
        }
    }

    /// Bắt đầu làm bài Quiz cho một challenge cụ thể (§7.1 & §11)
    public func beginQuiz(for challenge: PendingVocabularyChallenge) {
        if activeQuizChallenge?.id == challenge.id {
            return
        }
        store.updateChallengeStatus(id: challenge.id, status: .inProgress)
        store.recordEvent(
            name: "QUIZ_PRESENTED",
            details: "challenge=\(challenge.id.uuidString.prefix(8)) rule=\(challenge.appLimitRuleID)"
        )
        store.recordEvent(
            name: "QUIZ_STARTED",
            details: "challenge=\(challenge.id.uuidString.prefix(8)) rule=\(challenge.appLimitRuleID) questions=\(challenge.requiredQuestionCount)"
        )
        pendingChallenges = store.activePendingChallenges()
        activeQuizChallenge = challenge
    }

    /// Yêu cầu mở Quiz ngay cho một challenge cụ thể.
    public func requestOpenQuiz(for challenge: PendingVocabularyChallenge) {
        beginQuiz(for: challenge)
    }

    /// Trả về trạng thái bảo vệ hiện tại của một `AppLimitRule` (§10 V10.0).
    public func protectionState(for rule: AppLimitRule) -> RuleProtectionState {
        let ruleID = rule.id.uuidString.lowercased()
        let hasActiveChallenge = pendingChallenges.contains { $0.appLimitRuleID.lowercased() == ruleID }
        if hasActiveChallenge {
            return .shielded
        }
        let appliedTargets = store.eventTargets()
        let appliedRuleIDs = Set(appliedTargets.values.map { $0.ruleID.lowercased() })
        let context = RuleProtectionState.Context(
            isAuthorized: backend.isAuthorized,
            appliedRuleIDs: appliedRuleIDs,
            isActivityRegistered: isActivityRegistered,
            lastThresholdRuleID: store.string("last_threshold_rule_id"),
            lastThresholdAt: store.date("last_threshold_reached_at"),
            lastShieldClearedAt: store.date("last_shield_cleared_at"),
            isUnlockActive: store.isRuleCurrentlyUnlocked(ruleID: ruleID)
        )
        let input = MonitoringRuleInput(
            ruleID: rule.id,
            tokenData: rule.applicationTokenData,
            thresholdSeconds: rule.limitDurationSeconds,
            rewardSeconds: rule.rewardDurationSeconds,
            appDisplayName: rule.appDisplayName,
            isEnabled: rule.isEnabled
        )
        return RuleProtectionState.resolve(input, context: context)
    }

    /// Hoàn thành Quiz: xác nhận challenge, tạo UnlockSession, chỉ gỡ Shield của đúng ứng dụng đó,
    /// thiết lập cửa sổ chống khóa lại tức thì và đăng ký Reward Monitoring (§7.3, §8, §9).
    @discardableResult
    public func completeChallengeAndUnlock(
        _ challenge: PendingVocabularyChallenge?,
        fallbackRule: AppLimitRule?,
        unlockManager: UnlockSessionManager = .shared
    ) -> (unlockedAppName: String, grantedSeconds: Int, tokenData: Data, rewardOutcome: MonitoringSyncOutcome) {
        let grantedSeconds = challenge?.rewardDurationSeconds ?? fallbackRule?.rewardDurationSeconds ?? 2400
        let ruleIDString = challenge?.appLimitRuleID ?? fallbackRule?.id.uuidString.lowercased() ?? UUID().uuidString.lowercased()
        let ruleUUID = UUID(uuidString: ruleIDString) ?? fallbackRule?.id ?? UUID()
        let tokenData = challenge?.tokenData ?? fallbackRule?.applicationTokenData ?? Data()
        let appName = challenge?.appDisplayName ?? fallbackRule?.appDisplayName ?? "ứng dụng"

        store.recordEvent(
            name: "QUIZ_COMPLETED",
            details: "challenge=\(challenge?.id.uuidString.prefix(8) ?? "manual") rule=\(ruleIDString) granted=\(grantedSeconds)s"
        )

        if let challenge {
            store.updateChallengeStatus(id: challenge.id, status: .completed)
            store.recordEvent(
                name: "CHALLENGE_COMPLETED",
                details: "challenge=\(challenge.id.uuidString.prefix(8)) rule=\(ruleIDString)"
            )
        } else {
            // Đánh dấu hoàn thành cho mọi challenge khớp ruleID hoặc tokenData
            let tokenRef = SharedScreenTimeStore.shortHash(tokenData)
            for item in store.activePendingChallenges() where item.appLimitRuleID == ruleIDString || item.applicationTokenReference == tokenRef {
                store.updateChallengeStatus(id: item.id, status: .completed)
                store.recordEvent(
                    name: "CHALLENGE_COMPLETED",
                    details: "challenge=\(item.id.uuidString.prefix(8)) rule=\(ruleIDString)"
                )
            }
        }

        // §8.2: Đặt cửa sổ chống khóa lại ngay lập tức do callback cũ
        store.setRuleUnlockWindow(ruleID: ruleIDString, durationSeconds: grantedSeconds)

        // §8: Tạo UnlockSession & chỉ gỡ Shield của đúng tokenData mục tiêu
        _ = unlockManager.startUnlockSession(
            durationSeconds: grantedSeconds,
            ruleID: ruleUUID,
            challengeID: challenge?.id,
            reason: "quizCompleted",
            targetTokenData: tokenData,
            appDisplayName: appName
        )
        store.setLastUnlockGranted(seconds: grantedSeconds)
        isDebugShieldActive = false

        #if canImport(ManagedSettings)
        if !tokenData.isEmpty,
           let targetToken = try? PropertyListDecoder().decode(ApplicationToken.self, from: tokenData),
           let remainingShields = store.managedSettingsStore.shield.applications,
           remainingShields.contains(targetToken) {
            store.recordEvent(
                name: "UNLOCK_FAILED",
                details: "reason=shieldStillContainsTargetToken rule=\(ruleIDString)"
            )
        }
        #endif

        // §9: Thiết lập Reward Monitoring cho 40 phút tiếp theo
        let rewardOutcome = startRewardMonitoring(
            rewardSeconds: grantedSeconds,
            ruleID: ruleIDString,
            tokenData: tokenData
        )
        if case .failed(let err) = rewardOutcome {
            store.recordEvent(
                name: "UNLOCK_FAILED",
                details: "reason=rewardMonitoringFailed(\(err)) rule=\(ruleIDString)"
            )
        }

        pendingChallenges = store.activePendingChallenges()
        return (appName, grantedSeconds, tokenData, rewardOutcome)
    }

    @discardableResult
    public func sync(
        inputs: [MonitoringRuleInput],
        reason: MonitoringSyncReason,
        file: String = #fileID,
        line: Int = #line
    ) -> MonitoringSyncOutcome {
        let site = "\(file):\(line)"
        guard !isSyncing else {
            store.recordEvent(name: "SYNC_REJECTED_BUSY", details: "reason=\(reason.rawValue) site=\(site)")
            return .busy
        }
        isSyncing = true
        defer { isSyncing = false }

        let outcome = performSync(inputs: inputs, reason: reason, site: site)
        lastOutcome = outcome
        refreshRegistrationStatus()
        return outcome
    }

    private func performSync(inputs: [MonitoringRuleInput], reason: MonitoringSyncReason, site: String) -> MonitoringSyncOutcome {
        let desired = MonitoringConfiguration.make(from: inputs, store: store)
        desiredFingerprint = desired.isEmpty ? nil : desired.fingerprint

        guard backend.isAuthorized else {
            store.recordEvent(name: "START_MONITORING_SKIPPED_NO_AUTH", details: "reason=\(reason.rawValue) site=\(site)")
            return .skippedNoAuthorization
        }

        let registered = backend.registeredActivityNames().contains(MonitoringConfiguration.activityName)

        if desired.isEmpty {
            store.clearAllRuleUnlockWindows()
            UnlockSessionManager.shared.stopUnlockSession()
            let activeRewards = backend.registeredActivityNames().filter { ScreenTimeConstants.isRewardActivity($0) }
            if registered || !activeRewards.isEmpty || store.appliedFingerprint != nil {
                store.recordEvent(
                    name: "STOP_MONITORING_REQUESTED",
                    details: "reason=noValidRules(\(reason.rawValue)) site=\(site)"
                )
                backend.stopMonitoring(activities: [MonitoringConfiguration.activityName] + activeRewards)
                store.markStopped()
                store.saveEventTargets([:])
                store.saveActiveApplicationTokens([])
                return .stopped
            }
            return .skippedNoValidRules
        }

        if registered, desired.fingerprint == store.appliedFingerprint {
            store.recordEvent(
                name: "START_MONITORING_SKIPPED_UNCHANGED",
                details: "reason=\(reason.rawValue) fp=\(desired.fingerprint) rev=\(store.appliedRevision) site=\(site)"
            )
            return .skippedUnchanged
        }

        let revision = store.bumpDesiredRevision()
        // Xoá toàn bộ cửa sổ unlock cũ khi cấu hình giới hạn thay đổi để không bao giờ bỏ qua ngưỡng mới.
        store.clearAllRuleUnlockWindows()
        UnlockSessionManager.shared.stopUnlockSession()
        store.recordEvent(
            name: "CONFIGURATION_CHANGED",
            details: "reason=\(reason.rawValue) old=\(store.appliedFingerprint ?? "none") new=\(desired.fingerprint) registered=\(registered) rev=\(revision) site=\(site)"
        )

        // Ghi mapping trước khi đăng ký để extension luôn đọc được rule/token khi callback tới.
        var targets: [String: MonitoredEventTarget] = [:]
        for spec in desired.events {
            targets[spec.eventName] = MonitoredEventTarget(
                ruleID: spec.ruleID,
                tokenData: spec.tokenData,
                thresholdSeconds: spec.thresholdSeconds,
                rewardSeconds: spec.rewardSeconds,
                appDisplayName: spec.appDisplayName
            )
            store.clearWarningCycle(ruleID: spec.ruleID)
        }
        store.saveEventTargets(targets)
        store.saveActiveApplicationTokens(desired.events.map(\.tokenData))

        if registered {
            store.recordEvent(
                name: "STOP_MONITORING_REQUESTED",
                details: "reason=reconfigure(\(reason.rawValue)) site=\(site)"
            )
            backend.stopMonitoring(activities: [MonitoringConfiguration.activityName])
        }

        let thresholdSummary = desired.events.map { "\($0.thresholdSeconds)s" }.joined(separator: ",")
        store.recordEvent(
            name: "START_MONITORING_ATTEMPT",
            details: "events=\(desired.events.count) thresholds=\(thresholdSummary) past=\(MonitoringConfiguration.includesPastActivity) rev=\(revision)"
        )
        do {
            try backend.startLimitMonitoring(desired)
            store.markApplied(fingerprint: desired.fingerprint, revision: revision, ruleCount: desired.events.count, thresholdSummary: thresholdSummary)
            store.recordEvent(name: "START_MONITORING_SUCCESS", details: "fp=\(desired.fingerprint) rev=\(revision)")
            return .started(revision: revision)
        } catch {
            store.markStartFailed(error: error.localizedDescription)
            store.recordEvent(name: "START_MONITORING_FAILED", details: "\(error.localizedDescription) rev=\(revision)")
            return .failed(error.localizedDescription)
        }
    }

    /// Đăng ký activity thưởng RIÊNG (không động vào activity giới hạn chính).
    @discardableResult
    public func startRewardMonitoring(
        rewardSeconds: Int,
        ruleID: String? = nil,
        tokenData: Data? = nil
    ) -> MonitoringSyncOutcome {
        guard backend.isAuthorized else { return .skippedNoAuthorization }
        let tokens: [Data]
        if let tokenData, !tokenData.isEmpty {
            tokens = [tokenData]
        } else {
            tokens = store.getActiveApplicationTokensData()
        }
        guard !tokens.isEmpty else {
            store.recordEvent(name: "REWARD_MONITORING_SKIPPED", details: "no active tokens")
            return .skippedNoValidRules
        }
        let seconds = max(MonitoringConfiguration.minThresholdSeconds, rewardSeconds)
        let eventName = ruleID.map { ScreenTimeConstants.rewardEventPrefix + $0 } ?? ScreenTimeConstants.rewardEventRawName
        let activityName = ScreenTimeConstants.rewardActivityName(for: ruleID)

        if backend.registeredActivityNames().contains(activityName) {
            store.recordEvent(name: "STOP_MONITORING_REQUESTED", details: "reason=newRewardSession activity=\(activityName)")
            backend.stopMonitoring(activities: [activityName])
        }
        do {
            try backend.startRewardMonitoring(seconds: seconds, tokensData: tokens, eventName: eventName, activityName: activityName)
            store.recordEvent(
                name: "REWARD_MONITORING_STARTED",
                details: "activity=\(activityName) event=\(eventName) seconds=\(seconds) tokens=\(tokens.count)"
            )
            refreshRegistrationStatus()
            return .started(revision: store.appliedRevision)
        } catch {
            store.recordEvent(name: "REWARD_MONITORING_ERROR", details: error.localizedDescription)
            return .failed(error.localizedDescription)
        }
    }

    // MARK: - Debug Shield Test (§10 — Tách biệt hoàn toàn khỏi luồng thật)

    /// Áp dụng Shield thử nghiệm lên store `.scrollingoDebug` riêng biệt, KHÔNG bao giờ chạm vào store chính hoặc tạo challenge/unlock thật.
    @discardableResult
    public func applyDebugShield(tokensData: [Data], rules: [AppLimitRule] = []) -> Bool {
        guard backend.isAuthorized else {
            let msg = "Chưa được cấp quyền FamilyControls (.approved)."
            lastDebugShieldMessage = msg
            store.recordShieldError("DEBUG_SHIELD_NO_AUTH: \(msg)")
            return false
        }
        let tokens = Set(tokensData.compactMap { try? PropertyListDecoder().decode(ApplicationToken.self, from: $0) })
        guard !tokens.isEmpty else {
            let msg = "Chưa có ApplicationToken hợp lệ nào được chọn."
            lastDebugShieldMessage = msg
            store.recordShieldError("DEBUG_SHIELD_NO_TOKEN: \(msg)")
            return false
        }

        let debugStore = ManagedSettingsStore(named: .scrollingoDebug)
        debugStore.shield.applications = tokens
        let verifiedCount = debugStore.shield.applications?.count ?? tokens.count
        isDebugShieldActive = true

        let cmd = "ManagedSettingsStore(named: \(ScreenTimeConstants.debugShieldStoreRawName)).shield.applications = \(tokens.count) token(s)"
        lastDebugShieldMessage = "Đã áp dụng Debug Shield cho \(verifiedCount) ứng dụng (\(ScreenTimeConstants.debugShieldStoreRawName))."
        store.recordEvent(
            name: "DEBUG_SHIELD_APPLIED",
            details: "\(cmd)"
        )
        return true
    }

    /// Gỡ Shield thử nghiệm trên store `.scrollingoDebug` mà không ảnh hưởng luồng thật.
    public func clearDebugShield() {
        ManagedSettingsStore(named: .scrollingoDebug).shield.applications = nil
        isDebugShieldActive = false
        lastDebugShieldMessage = "Đã gỡ Debug Shield (\(ScreenTimeConstants.debugShieldStoreRawName))."
        store.recordEvent(name: "DEBUG_SHIELD_CLEARED", details: "store=\(ScreenTimeConstants.debugShieldStoreRawName)")
    }
}

/// Điều phối viên chuyên trách định tuyến PendingVocabularyChallenge -> Quiz (§4.1 V11.0).
public typealias QuizNavigationCoordinator = ScreenTimeMonitoringCoordinator

// MARK: - Rule protection state (§10 V10.0)

public enum RuleProtectionState: String, Sendable, CaseIterable {
    case needsApplicationSelection
    case needsAuthorization
    case ready
    case monitoring
    case warning
    case thresholdReached
    case shielded
    case quizInProgress
    case temporarilyUnlocked
    case rewardActive
    case paused
    case error

    public var title: String {
        switch self {
        case .needsApplicationSelection, .needsAuthorization, .ready:
            return "Cần thiết lập"
        case .monitoring, .warning:
            return "Đang bảo vệ"
        case .thresholdReached, .shielded, .quizInProgress:
            return "Đến giờ học"
        case .temporarilyUnlocked, .rewardActive:
            return "Đang thưởng thời gian"
        case .paused:
            return "Tạm dừng"
        case .error:
            return "Có lỗi"
        }
    }

    /// Chỉ những trạng thái hợp lệ mới được hiển thị toggle bảo vệ.
    public var allowsToggle: Bool {
        self != .needsApplicationSelection && self != .needsAuthorization
    }

    public struct Context: Sendable {
        public var isAuthorized: Bool
        public var appliedRuleIDs: Set<String>
        public var isActivityRegistered: Bool
        public var lastThresholdRuleID: String?
        public var lastThresholdAt: Date?
        public var lastShieldClearedAt: Date?
        public var isUnlockActive: Bool

        public init(isAuthorized: Bool, appliedRuleIDs: Set<String>, isActivityRegistered: Bool,
                    lastThresholdRuleID: String?, lastThresholdAt: Date?, lastShieldClearedAt: Date?, isUnlockActive: Bool) {
            self.isAuthorized = isAuthorized
            self.appliedRuleIDs = appliedRuleIDs
            self.isActivityRegistered = isActivityRegistered
            self.lastThresholdRuleID = lastThresholdRuleID
            self.lastThresholdAt = lastThresholdAt
            self.lastShieldClearedAt = lastShieldClearedAt
            self.isUnlockActive = isUnlockActive
        }
    }

    public static func resolve(_ input: MonitoringRuleInput, context: Context) -> RuleProtectionState {
        if input.tokenData.isEmpty { return .needsApplicationSelection }
        if !context.isAuthorized { return .needsAuthorization }
        if !input.isEnabled { return .paused }
        if !MonitoringConfiguration.isValidThreshold(input.thresholdSeconds) { return .error }

        let ruleID = input.ruleID.uuidString.lowercased()
        if context.lastThresholdRuleID == ruleID, let reachedAt = context.lastThresholdAt {
            let clearedAfter = context.lastShieldClearedAt.map { $0 > reachedAt } ?? false
            if !clearedAfter && Calendar.current.isDateInToday(reachedAt) { return .shielded }
        }
        if context.isUnlockActive { return .rewardActive }
        if context.isActivityRegistered && context.appliedRuleIDs.contains(ruleID) { return .monitoring }
        return .ready
    }
}

// MARK: - SwiftData bridge

extension ScreenTimeMonitoringCoordinator {
    /// Lưu context (ghi lỗi nếu thất bại) rồi đồng bộ từ dữ liệu ĐÃ LƯU — tránh dùng @Query cũ còn chứa rule đã xóa.
    /// Chỉ gọi khi người dùng thực sự thay đổi cấu hình (thêm/chọn lại/sửa/bật-tắt/xóa) hoặc khi quyền thay đổi.
    @discardableResult
    public func saveAndSync(
        context: ModelContext,
        reason: MonitoringSyncReason,
        file: String = #fileID,
        line: Int = #line
    ) -> MonitoringSyncOutcome {
        do {
            try context.save()
        } catch {
            SharedScreenTimeStore.shared.recordEvent(name: "SWIFTDATA_SAVE_FAILED", details: "\(error.localizedDescription) reason=\(reason.rawValue)")
        }
        let rules = (try? context.fetch(FetchDescriptor<AppLimitRule>())) ?? []
        return sync(inputs: rules.map(\.monitoringInput), reason: reason, file: file, line: line)
    }
}
