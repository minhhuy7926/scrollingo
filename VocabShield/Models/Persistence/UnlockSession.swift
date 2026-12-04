import Foundation
import SwiftData

/// Trạng thái vòng đời của một phiên mở khóa ứng dụng
public enum UnlockSessionStatus: String, CaseIterable, Codable, Sendable {
    case pending    = "pending"
    case active     = "active"
    case exhausted  = "exhausted"
    case expired    = "expired"
    case paused     = "paused"
    case cancelled  = "cancelled"
    case error      = "error"
}

/// Mô hình phiên mở khóa ứng dụng sau khi hoàn thành bài Quiz từ vựng (Section 5)
@Model
public final class UnlockSession {
    @Attribute(.unique) public var id: UUID
    public var appLimitRuleID: UUID
    public var vocabularyChallengeID: UUID?
    public var startedAt: Date
    public var completedAt: Date?
    
    /// Thời lượng mở khóa được cấp (tính bằng GIÂY, ví dụ 40 phút = 2400s)
    public var grantedDurationSeconds: Int
    
    /// Thời gian sử dụng thực tế đã tiêu thụ (tính bằng GIÂY, đo lường bởi DeviceActivity)
    public var consumedDurationSeconds: Int
    
    /// Thời gian còn lại (tính bằng GIÂY)
    public var remainingDurationSeconds: Int
    
    /// Chế độ mở khóa ("rewardTime", "sessionReset")
    public var unlockMode: String
    
    /// Lý do mở khóa ("quizCompleted", "emergencyExit")
    public var unlockReason: String
    
    /// Trạng thái phiên ("pending", "active", "exhausted", "expired", "paused", "cancelled", "error")
    public var sessionStatusRaw: String
    
    public var monitoringRevision: Int
    public var lastUpdatedAt: Date

    public var status: UnlockSessionStatus {
        get { UnlockSessionStatus(rawValue: sessionStatusRaw) ?? .pending }
        set { sessionStatusRaw = newValue.rawValue }
    }

    public var sessionStatus: UnlockSessionStatus {
        get { status }
        set { status = newValue }
    }

    public var isStillValid: Bool {
        status == .active && remainingDurationSeconds > 0
    }

    public init(
        id: UUID = UUID(),
        appLimitRuleID: UUID,
        vocabularyChallengeID: UUID? = nil,
        startedAt: Date = Date(),
        completedAt: Date? = nil,
        grantedDurationSeconds: Int = 2400, // 40 phút mặc định
        consumedDurationSeconds: Int = 0,
        remainingDurationSeconds: Int = 2400,
        unlockMode: String = "rewardTime",
        unlockReason: String = "quizCompleted",
        sessionStatusRaw: String = "active",
        monitoringRevision: Int = 1,
        lastUpdatedAt: Date = Date()
    ) {
        self.id = id
        self.appLimitRuleID = appLimitRuleID
        self.vocabularyChallengeID = vocabularyChallengeID
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.grantedDurationSeconds = grantedDurationSeconds
        self.consumedDurationSeconds = consumedDurationSeconds
        self.remainingDurationSeconds = remainingDurationSeconds
        self.unlockMode = unlockMode
        self.unlockReason = unlockReason
        self.sessionStatusRaw = sessionStatusRaw
        self.monitoringRevision = monitoringRevision
        self.lastUpdatedAt = lastUpdatedAt
    }
}
