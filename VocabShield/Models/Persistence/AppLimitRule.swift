import Foundation
import SwiftData
#if canImport(ManagedSettings)
import ManagedSettings
#endif

/// Chế độ mở khóa sau khi hoàn thành bài Quiz từ vựng
public enum AppLimitMode: String, CaseIterable, Codable, Sendable {
    case rewardTime   = "rewardTime"   // MODE A: Thưởng thời gian sử dụng (mặc định 40 phút)
    case sessionReset = "sessionReset" // MODE B: Đặt lại khi mở ứng dụng lần tiếp theo (Chưa hỗ trợ do API iOS)

    public var title: String {
        switch self {
        case .rewardTime:   return "Thưởng thời gian"
        case .sessionReset: return "Đặt lại theo phiên"
        }
    }

    /// Trạng thái hỗ trợ chính thức từ Apple Screen Time API
    public var isSupportedByAppleAPI: Bool {
        switch self {
        case .rewardTime:   return true
        case .sessionReset: return false
        }
    }

    public var statusDescription: String {
        switch self {
        case .rewardTime:
            return "Khả dụng • Được đo lường và bảo đảm bởi Apple DeviceActivity cumulative threshold."
        case .sessionReset:
            return "Chưa thể kích hoạt • Apple iOS không cung cấp callback phát hiện người dùng thoát/mở ứng dụng ngoài nền."
        }
    }
}

@Model
public final class AppLimitRule {
    @Attribute(.unique) public var id: UUID
    public var appDisplayName: String
    public var applicationTokenData: Data
    
    /// Thời gian sử dụng trước khi phải làm Quiz (tính bằng GIÂY, chuẩn canonical)
    public var limitDurationSeconds: Int = 300 // 5 phút = 300 giây
    
    /// Thời gian thưởng sử dụng sau khi hoàn thành Quiz (tính bằng GIÂY, mặc định 40 phút = 2400 giây)
    public var rewardDurationSeconds: Int = 2400 // 40 phút = 2400 giây
    
    public var isEnabled: Bool
    public var createdAt: Date
    public var lastModifiedAt: Date
    public var desiredStateRaw: String // "monitoring", "paused", "disabled"
    public var appliedStateRaw: String // "active", "pending", "failed"
    public var limitModeRaw: String = "rewardTime"

    public var limitMode: AppLimitMode {
        get { AppLimitMode(rawValue: limitModeRaw) ?? .rewardTime }
        set { limitModeRaw = newValue.rawValue }
    }

    #if canImport(ManagedSettings)
    public var applicationToken: ApplicationToken? {
        get {
            guard !applicationTokenData.isEmpty else { return nil }
            return try? PropertyListDecoder().decode(ApplicationToken.self, from: applicationTokenData)
        }
        set {
            if let token = newValue {
                applicationTokenData = (try? PropertyListEncoder().encode(token)) ?? Data()
            } else {
                applicationTokenData = Data()
            }
        }
    }
    #endif

    // MARK: - Computed Properties & Time Conversions (Tránh triệt để lỗi 1 phút -> 60 phút)
    public var limitMinutes: Int {
        get { limitDurationSeconds / 60 }
        set { limitDurationSeconds = max(0, (newValue * 60) + limitSecondsRemainder) }
    }

    public var limitSecondsRemainder: Int {
        get { limitDurationSeconds % 60 }
        set { limitDurationSeconds = max(0, (limitMinutes * 60) + max(0, min(59, newValue))) }
    }

    public var rewardMinutes: Int {
        get { rewardDurationSeconds / 60 }
        set { rewardDurationSeconds = max(0, (newValue * 60) + rewardSecondsRemainder) }
    }

    public var rewardSecondsRemainder: Int {
        get { rewardDurationSeconds % 60 }
        set { rewardDurationSeconds = max(0, (rewardMinutes * 60) + max(0, min(59, newValue))) }
    }

    /// Tương thích ngược với các thành phần cũ
    public var dailyLimitMinutes: Int {
        get { limitMinutes }
        set { limitMinutes = newValue }
    }

    public var formattedLimitTime: String {
        String(format: "%02d phút %02d giây", limitMinutes, limitSecondsRemainder)
    }

    public var formattedRewardTime: String {
        String(format: "%02d phút %02d giây", rewardMinutes, rewardSecondsRemainder)
    }

    public init(
        id: UUID = UUID(),
        appDisplayName: String,
        applicationTokenData: Data = Data(),
        limitDurationSeconds: Int = 300, // 5 phút
        rewardDurationSeconds: Int = 2400, // 40 phút
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        lastModifiedAt: Date = Date(),
        desiredStateRaw: String = "monitoring",
        appliedStateRaw: String = "pending",
        limitModeRaw: String = "rewardTime"
    ) {
        self.id = id
        self.appDisplayName = appDisplayName
        self.applicationTokenData = applicationTokenData
        self.limitDurationSeconds = limitDurationSeconds
        self.rewardDurationSeconds = rewardDurationSeconds
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.lastModifiedAt = lastModifiedAt
        self.desiredStateRaw = desiredStateRaw
        self.appliedStateRaw = appliedStateRaw
        self.limitModeRaw = limitModeRaw
    }

    /// Initializer tiện ích tương thích với minutes cũ
    public convenience init(
        id: UUID = UUID(),
        appDisplayName: String,
        applicationTokenData: Data = Data(),
        dailyLimitMinutes: Int,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        lastModifiedAt: Date = Date(),
        desiredStateRaw: String = "monitoring",
        appliedStateRaw: String = "pending",
        limitModeRaw: String = "rewardTime"
    ) {
        self.init(
            id: id,
            appDisplayName: appDisplayName,
            applicationTokenData: applicationTokenData,
            limitDurationSeconds: dailyLimitMinutes * 60,
            rewardDurationSeconds: 40 * 60,
            isEnabled: isEnabled,
            createdAt: createdAt,
            lastModifiedAt: lastModifiedAt,
            desiredStateRaw: desiredStateRaw,
            appliedStateRaw: appliedStateRaw,
            limitModeRaw: limitModeRaw
        )
    }

    /// Initializer tiện ích trực quan với phút, giây và AppLimitMode
    public convenience init(
        id: UUID = UUID(),
        appDisplayName: String,
        applicationTokenData: Data = Data(),
        limitMinutes: Int,
        limitSeconds: Int = 0,
        rewardMinutes: Int = 40,
        rewardSeconds: Int = 0,
        isEnabled: Bool = true,
        limitMode: AppLimitMode = .rewardTime
    ) {
        self.init(
            id: id,
            appDisplayName: appDisplayName,
            applicationTokenData: applicationTokenData,
            limitDurationSeconds: (limitMinutes * 60) + limitSeconds,
            rewardDurationSeconds: (rewardMinutes * 60) + rewardSeconds,
            isEnabled: isEnabled,
            limitModeRaw: limitMode.rawValue
        )
    }

    /// Tự động chuyển đổi an toàn mọi rule cũ dùng `"sessionReset"` sang `"rewardTime"` mà giữ nguyên
    /// thời lượng, `applicationTokenData` và trạng thái bật/tắt (V27.0 §6.2, TC24).
    @MainActor
    @discardableResult
    public static func migrateLegacySessionResetRulesIfNeeded(context: ModelContext) -> Int {
        let sessionResetRaw = AppLimitMode.sessionReset.rawValue
        let descriptor = FetchDescriptor<AppLimitRule>(
            predicate: #Predicate<AppLimitRule> { $0.limitModeRaw == sessionResetRaw }
        )
        let legacyRules = (try? context.fetch(descriptor)) ?? []
        guard !legacyRules.isEmpty else { return 0 }

        let now = Date()
        for rule in legacyRules {
            rule.limitModeRaw = AppLimitMode.rewardTime.rawValue
            if rule.rewardDurationSeconds <= 0 {
                rule.rewardDurationSeconds = 2400
            }
            if rule.limitDurationSeconds <= 0 {
                rule.limitDurationSeconds = 300
            }
            rule.lastModifiedAt = now
        }
        try? context.save()
        return legacyRules.count
    }
}
