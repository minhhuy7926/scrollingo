import Foundation
import Combine
#if canImport(ManagedSettings)
import ManagedSettings
#endif

/// Trình quản lý chế độ Thoát khẩn cấp (Emergency Exit)
/// Theo PRD: Cho phép người dùng mở khóa khẩn cấp tối đa 2 lần/ngày, mỗi lần 15 phút.
public final class EmergencyExitManager: ObservableObject, @unchecked Sendable {
    public static let shared = EmergencyExitManager(
        persistenceStore: .shared,
        backend: SystemMonitoringBackend()
    )

    public static let maxEmergencyPerDay: Int = 2
    public static let emergencyDurationMinutes: Int = 15

    @Published public private(set) var remainingCountToday: Int = 2
    @Published public private(set) var activeEmergencyExpiresAt: Date?
    @Published public private(set) var isEmergencyActive: Bool = false

    private var lastUsedDate: Date?
    private let persistenceStore: SharedScreenTimeStore?
    private let backend: MonitoringBackend?

    #if canImport(ManagedSettings)
    private let store = ManagedSettingsStore(named: .scrollingo)
    #endif

    public init(persistenceStore: SharedScreenTimeStore? = nil, backend: MonitoringBackend? = nil) {
        self.persistenceStore = persistenceStore
        self.backend = backend
        if let persistenceStore {
            let saved = persistenceStore.loadEmergencyState()
            if let savedRemaining = saved.remainingCount {
                self.remainingCountToday = min(Self.maxEmergencyPerDay, max(0, savedRemaining))
            }
            self.lastUsedDate = saved.lastUsedAt
            self.activeEmergencyExpiresAt = saved.activeExpiresAt
            self.isEmergencyActive = (saved.activeExpiresAt != nil)
            checkAndResetDailyAllowance()
            if isEmergencyActive {
                _ = checkValidity()
            }
        } else {
            checkAndResetDailyAllowance()
        }
    }

    private func persistState() {
        persistenceStore?.saveEmergencyState(
            remainingCount: remainingCountToday,
            lastUsedAt: lastUsedDate,
            activeExpiresAt: activeEmergencyExpiresAt
        )
    }

    /// Reset số lượt nếu đã qua ngày mới
    public func checkAndResetDailyAllowance(currentTime: Date = Date(), calendar: Calendar = .current) {
        if let last = lastUsedDate, !calendar.isDate(last, inSameDayAs: currentTime) {
            let expiredDuringRollover = isEmergencyActive
            remainingCountToday = Self.maxEmergencyPerDay
            lastUsedDate = nil
            isEmergencyActive = false
            activeEmergencyExpiresAt = nil
            persistState()
            if expiredDuringRollover {
                backend?.stopMonitoring(activities: [ScreenTimeConstants.emergencyActivityRawName])
                persistenceStore?.reapplyShieldsAfterEmergencyIfNeeded(trigger: "dailyReset", now: currentTime)
            }
        }
    }

    /// Kiểm tra xem người dùng có thể kích hoạt thoát khẩn cấp hay không
    public func canActivateEmergency(currentTime: Date = Date()) -> Bool {
        if isEmergencyActive {
            _ = checkValidity(currentTime: currentTime)
        }
        checkAndResetDailyAllowance(currentTime: currentTime)
        return remainingCountToday > 0 && !isEmergencyActive
    }

    /// Kích hoạt thoát khẩn cấp
    @discardableResult
    public func activateEmergency(currentTime: Date = Date()) -> Bool {
        guard canActivateEmergency(currentTime: currentTime) else {
            return false
        }

        remainingCountToday -= 1
        lastUsedDate = currentTime
        let expiration = currentTime.addingTimeInterval(Double(Self.emergencyDurationMinutes * 60))
        activeEmergencyExpiresAt = expiration
        isEmergencyActive = true

        let targetStore = persistenceStore ?? .shared
        let activeChallenges = targetStore.activePendingChallenges()
        var suspendedTokensData = Set(activeChallenges.map(\.tokenData).filter { !$0.isEmpty })
        #if canImport(ManagedSettings)
        if let currentShielded = store.shield.applications {
            for token in currentShielded {
                if let encoded = try? PropertyListEncoder().encode(token), !encoded.isEmpty {
                    suspendedTokensData.insert(encoded)
                }
            }
        }
        #endif

        persistenceStore?.saveEmergencySuspendedState(
            tokensData: Array(suspendedTokensData),
            challenges: activeChallenges
        )
        persistState()

        targetStore.recordEvent(
            name: "SHIELD_REMOVE_REQUESTED",
            details: "reason=emergencyExit duration=\(Self.emergencyDurationMinutes)m"
        )
        #if canImport(ManagedSettings)
        store.shield.applications = nil
        ManagedSettingsStore(named: .scrollingoDebug).shield.applications = nil
        #endif
        targetStore.cancelAllPendingChallenges(reason: "emergencyExit")
        targetStore.recordShieldRemoved(reason: "emergencyExit", remainingCount: 0)

        if let backend, backend.isAuthorized {
            try? backend.startEmergencyMonitoring(durationSeconds: Self.emergencyDurationMinutes * 60)
        }

        return true
    }

    /// Kết thúc chế độ thoát khẩn cấp
    public func endEmergency(currentTime: Date = Date(), reapplyShields: Bool = true) {
        isEmergencyActive = false
        activeEmergencyExpiresAt = nil
        persistState()
        backend?.stopMonitoring(activities: [ScreenTimeConstants.emergencyActivityRawName])
        if reapplyShields {
            persistenceStore?.reapplyShieldsAfterEmergencyIfNeeded(trigger: "endEmergency", now: currentTime)
        }
    }

    /// Kiểm tra trạng thái hiệu lực hiện tại
    public func checkValidity(currentTime: Date = Date()) -> Bool {
        checkAndResetDailyAllowance(currentTime: currentTime)
        guard isEmergencyActive, let expiresAt = activeEmergencyExpiresAt else {
            isEmergencyActive = false
            return false
        }

        if currentTime < expiresAt {
            return true
        } else {
            endEmergency(currentTime: currentTime, reapplyShields: true)
            return false
        }
    }
}
