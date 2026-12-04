import Foundation
import Combine
#if canImport(ManagedSettings)
import ManagedSettings
#endif

/// Trình quản lý phiên mở khóa ứng dụng sau khi hoàn thành bài kiểm tra từ vựng
public final class UnlockSessionManager: ObservableObject, @unchecked Sendable {
    public static let shared = UnlockSessionManager()

    @Published public private(set) var isUnlocked: Bool = false
    @Published public private(set) var unlockExpiresAt: Date?
    @Published public private(set) var currentSession: UnlockSession?

    #if canImport(ManagedSettings)
    private let store = ManagedSettingsStore(named: .scrollingo)
    #endif

    public init() {}

    /// Bắt đầu phiên mở khóa ứng dụng với thời gian thưởng (chuẩn canonical giây, mặc định 40 phút = 2400s)
    @discardableResult
    public func startUnlockSession(
        durationSeconds: Int = 2400,
        ruleID: UUID = UUID(),
        challengeID: UUID? = nil,
        reason: String = "quizCompleted",
        targetTokenData: Data? = nil,
        appDisplayName: String = "Ứng dụng giải trí"
    ) -> UnlockSession {
        let expiration = Date().addingTimeInterval(Double(durationSeconds))
        self.unlockExpiresAt = expiration
        self.isUnlocked = true

        let shared = SharedScreenTimeStore.shared
        shared.recordEvent(
            name: "SHIELD_REMOVE_REQUESTED",
            details: "rule=\(ruleID.uuidString.lowercased()) reason=\(reason)"
        )

        var remainingShielded = 0
        #if canImport(ManagedSettings)
        if let tokenData = targetTokenData,
           !tokenData.isEmpty,
           let targetToken = try? PropertyListDecoder().decode(ApplicationToken.self, from: tokenData) {
            // §8: Chỉ gỡ Shield của đúng ứng dụng vừa hoàn thành Quiz, giữ nguyên Shield của ứng dụng khác
            var current = store.shield.applications ?? Set<ApplicationToken>()
            current.remove(targetToken)
            remainingShielded = current.count
            store.shield.applications = current.isEmpty ? nil : current
        } else {
            store.shield.applications = nil
            remainingShielded = 0
        }
        ManagedSettingsStore(named: .scrollingoDebug).shield.applications = nil
        #endif
        shared.recordShieldRemoved(reason: "unlockSession(\(reason))", remainingCount: remainingShielded)

        let session = UnlockSession(
            appLimitRuleID: ruleID,
            vocabularyChallengeID: challengeID,
            startedAt: Date(),
            grantedDurationSeconds: durationSeconds,
            consumedDurationSeconds: 0,
            remainingDurationSeconds: durationSeconds,
            unlockMode: "rewardTime",
            unlockReason: reason,
            sessionStatusRaw: "active"
        )
        self.currentSession = session
        shared.recordEvent(
            name: "UNLOCK_CREATED",
            details: "id=\(session.id.uuidString.prefix(8)) rule=\(ruleID.uuidString.lowercased()) duration=\(durationSeconds)s reason=\(reason)"
        )
        shared.recordEvent(
            name: "UNLOCK_SESSION_CREATED",
            details: "id=\(session.id.uuidString.prefix(8)) rule=\(ruleID.uuidString.lowercased()) duration=\(durationSeconds)s reason=\(reason)"
        )
        #if canImport(ActivityKit)
        ScrollingoUnlockLiveActivityManager.startOrUpdate(
            appDisplayName: appDisplayName,
            durationSeconds: durationSeconds,
            expiresAt: expiration
        )
        #endif
        return session
    }

    /// Tương thích ngược nhận số phút
    public func startUnlockSession(durationMinutes: Int) {
        _ = startUnlockSession(durationSeconds: durationMinutes * 60)
    }

    /// Kết thúc phiên mở khóa và tái áp dụng khiên chắn
    public func stopUnlockSession() {
        self.isUnlocked = false
        self.unlockExpiresAt = nil
        self.currentSession?.sessionStatusRaw = "exhausted"
        self.currentSession = nil
        #if canImport(ActivityKit)
        ScrollingoUnlockLiveActivityManager.endAll()
        #endif
    }

    /// Kiểm tra phiên mở khóa còn hiệu lực hay không
    public func checkSessionValidity(currentTime: Date = Date()) -> Bool {
        guard let expiresAt = unlockExpiresAt else {
            isUnlocked = false
            return false
        }

        if currentTime < expiresAt {
            isUnlocked = true
            return true
        } else {
            stopUnlockSession()
            return false
        }
    }

    /// Số phút còn lại trong phiên mở khóa (tính trần)
    public func remainingMinutes(currentTime: Date = Date()) -> Int {
        guard let expiresAt = unlockExpiresAt, expiresAt > currentTime else { return 0 }
        let diff = expiresAt.timeIntervalSince(currentTime)
        return max(0, Int(ceil(diff / 60.0)))
    }

    /// Số giây còn lại trong phiên mở khóa
    public func remainingSeconds(currentTime: Date = Date()) -> Int {
        guard let expiresAt = unlockExpiresAt, expiresAt > currentTime else { return 0 }
        let diff = expiresAt.timeIntervalSince(currentTime)
        return max(0, Int(diff))
    }
}
