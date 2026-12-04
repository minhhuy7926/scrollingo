import Foundation
import UserNotifications
#if canImport(DeviceActivity)
import DeviceActivity
#endif
#if canImport(ManagedSettings)
import ManagedSettings
#endif

/// Trình xử lý sự kiện ngắt quãng & ngưỡng thời gian của DeviceActivity
public final class DeviceActivityMonitorService: Sendable {
    public static let shared = DeviceActivityMonitorService()

    public init() {}

    /// Xử lý khi người dùng chạm ngưỡng giới hạn thời gian (Event threshold reached)
    public func handleThresholdReached(
        activityName: String,
        shieldManager: ScreenTimeManager = .shared
    ) {
        // Tái kích hoạt khiên chắn
        #if canImport(ManagedSettings)
        let store = SharedScreenTimeStore.shared.managedSettingsStore
        let tokens = SharedScreenTimeStore.shared.getActiveApplicationTokens()
        if !tokens.isEmpty {
            store.shield.applications = tokens
            SharedScreenTimeStore.shared.recordShieldApplied(
                requestedCount: tokens.count,
                totalShielded: tokens.count,
                command: "DeviceActivityMonitorService.handleThresholdReached",
                storeName: ScreenTimeConstants.mainShieldStoreRawName
            )
        } else {
            SharedScreenTimeStore.shared.recordShieldError("Không có ApplicationToken hợp lệ khi đạt ngưỡng")
        }
        #endif

        // Gửi thông báo cục bộ nhắc nhở người dùng
        sendShieldTriggerNotification(activityName: activityName)
    }

    /// Xử lý khi bắt đầu khung giờ theo dõi (Interval start - mặc định 00:00)
    public func handleIntervalDidStart() {
        // Đồng bộ lại trạng thái hàng ngày
        EmergencyExitManager.shared.checkAndResetDailyAllowance()
    }

    /// Xử lý khi kết thúc khung giờ theo dõi (Interval end - 23:59)
    public func handleIntervalDidEnd() {
        // Tạm dỡ khiên chắn ban đêm nếu không có giới hạn cố định
    }

    private func sendShieldTriggerNotification(activityName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Scrollingo • Đến giờ ôn từ"
        content.body = "Bạn đã hết thời gian giải trí. Chạm để làm bài từ vựng và mở khóa."
        content.threadIdentifier = "scrollingo.screentime"
        content.categoryIdentifier = NotificationScheduler.screenTimeCategoryIdentifier
        content.sound = .default

        let requestIdentifier = "scrollingo.screentime.threshold"
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [requestIdentifier])

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: requestIdentifier, content: content, trigger: trigger)
        center.add(request)
    }
}
