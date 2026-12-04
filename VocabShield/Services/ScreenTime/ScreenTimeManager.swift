import Foundation
import Combine
#if canImport(FamilyControls)
import FamilyControls
#endif

/// Protocol quản lý Screen Time cho phép Dependency Injection & kiểm thử độc lập
public protocol ScreenTimeManaging: Sendable {
    func requestAuthorization() async throws -> Bool
    func isAuthorized() -> Bool
    func validateDailyLimit(minutes: Int) -> Bool
    func reconcile(rules: [AppLimitRule]) -> [AppLimitRule]
}

/// Quản lý quyền FamilyControls & tùy chọn kiểm thử.
/// LƯU Ý V7: lớp này KHÔNG còn gọi start/stopMonitoring. Mọi đăng ký DeviceActivity đi qua
/// `ScreenTimeMonitoringCoordinator` để bảo đảm idempotent và có log lý do/call site.
public final class ScreenTimeManager: ObservableObject, ScreenTimeManaging, @unchecked Sendable {
    public static let shared = ScreenTimeManager()

    public static let minDailyLimitMinutes: Int = 5
    public static let maxDailyLimitMinutes: Int = 180
    public static let defaultDailyLimitMinutes: Int = 30
    private static let developerModeKey = "developer_test_mode_enabled"

    @Published public var authorizationStatusRaw: String = "notDetermined"
    /// Cho phép đặt ngưỡng 1–4 phút trong màn hình chỉnh. Được lưu lại giữa các lần mở app.
    /// Bật/tắt chế độ này KHÔNG làm đăng ký lại monitoring.
    @Published public var isDeveloperTestMode: Bool {
        didSet { UserDefaults.standard.set(isDeveloperTestMode, forKey: Self.developerModeKey) }
    }

    public var isAppGroupAccessible: Bool {
        SharedScreenTimeStore.shared.isAppGroupContainerAccessible
    }

    public init() {
        self.isDeveloperTestMode = UserDefaults.standard.bool(forKey: Self.developerModeKey)
        checkCurrentStatus()
    }

    /// Kiểm tra trạng thái cấp quyền hiện tại (chỉ đọc)
    public func checkCurrentStatus() {
        #if canImport(FamilyControls)
        let status = AuthorizationCenter.shared.authorizationStatus
        let raw: String
        switch status {
        case .approved: raw = "approved"
        case .denied: raw = "denied"
        case .notDetermined: raw = "notDetermined"
        @unknown default: raw = "unknown"
        }
        if authorizationStatusRaw != raw { authorizationStatusRaw = raw }
        #else
        authorizationStatusRaw = "notDetermined"
        #endif
    }

    /// Yêu cầu cấp quyền Screen Time từ người dùng
    public func requestAuthorization() async throws -> Bool {
        #if canImport(FamilyControls)
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
            print("ScreenTime authorization failed: \(error)")
        }
        await MainActor.run { checkCurrentStatus() }
        _ = await NotificationScheduler.shared.requestAuthorization()
        return isAuthorized()
        #else
        return false
        #endif
    }

    public func isAuthorized() -> Bool {
        #if canImport(FamilyControls)
        return AuthorizationCenter.shared.authorizationStatus == .approved
        #else
        return false
        #endif
    }

    /// Kiểm tra ngưỡng nhập trong UI (5–180 phút; 1 phút khi bật Developer Test Mode)
    public func validateDailyLimit(minutes: Int) -> Bool {
        let minLimit = isDeveloperTestMode ? 1 : 5
        return minutes >= minLimit && minutes <= Self.maxDailyLimitMinutes
    }

    /// Đối chiếu trạng thái hiển thị của rule. Không ghi `lastModifiedAt` (thao tác chỉ đọc
    /// không được tạo thay đổi dữ liệu) và không đăng ký monitoring.
    public func reconcile(rules: [AppLimitRule]) -> [AppLimitRule] {
        let authorized = isAuthorized()
        for rule in rules {
            let newState: String
            if !rule.isEnabled || rule.desiredStateRaw == "disabled" {
                newState = "disabled"
            } else if !MonitoringConfiguration.isValidThreshold(rule.limitDurationSeconds) {
                newState = "failed"
            } else if !authorized || rule.applicationTokenData.isEmpty {
                newState = "pending"
            } else if rule.desiredStateRaw == "paused" {
                newState = "pending"
            } else {
                newState = "active"
            }
            if rule.appliedStateRaw != newState { rule.appliedStateRaw = newState }
        }
        return rules
    }
}

public enum ScreenTimeError: Error {
    case unauthorized
    case invalidLimitMinutes
}

extension AppLimitRule {
    /// Ảnh chụp thuần của rule để đưa vào coordinator.
    public var monitoringInput: MonitoringRuleInput {
        MonitoringRuleInput(
            ruleID: id,
            tokenData: applicationTokenData,
            thresholdSeconds: limitDurationSeconds,
            rewardSeconds: rewardDurationSeconds,
            appDisplayName: appDisplayName,
            isEnabled: isEnabled
        )
    }
}
