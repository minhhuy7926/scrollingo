import Foundation
import SwiftUI
#if canImport(ManagedSettingsUI)
import ManagedSettingsUI
#endif

/// Cấu trúc dữ liệu cấu hình giao diện Khiên Chắn (Shield)
public struct ShieldContent: Equatable, Sendable {
    public let title: String
    public let subtitle: String
    public let primaryButtonLabel: String
    public let secondaryButtonLabel: String?
    public let deepLinkURL: URL

    public init(
        title: String,
        subtitle: String,
        primaryButtonLabel: String,
        secondaryButtonLabel: String?,
        deepLinkURL: URL
    ) {
        self.title = title
        self.subtitle = subtitle
        self.primaryButtonLabel = primaryButtonLabel
        self.secondaryButtonLabel = secondaryButtonLabel
        self.deepLinkURL = deepLinkURL
    }
}

/// Dịch vụ khởi tạo nội dung cho ShieldConfigurationExtension
public final class ShieldConfigurationService: Sendable {
    public static let shared = ShieldConfigurationService()

    public init() {}

    /// Tạo nội dung hiển thị trên màn hình khiên chắn khi người dùng bị khóa ứng dụng
    public func makeShieldContent(
        appName: String? = nil,
        remainingEmergencyUses: Int = 2
    ) -> ShieldContent {
        let appDisplay = appName != nil ? "ứng dụng \(appName!)" : "ứng dụng giải trí"
        let title = "Scrollingo — Đến giờ học rồi!"
        let subtitle = "Bạn đã dùng hết thời gian cho \(appDisplay). Hãy hoàn thành 1 bài kiểm tra từ vựng ngắn để mở khóa tiếp tục sử dụng nhé!"
        let primaryBtn = "Làm bài kiểm tra ngay"

        let secondaryBtn: String? = remainingEmergencyUses > 0
            ? "Thoát khẩn cấp (còn \(remainingEmergencyUses) lần)"
            : nil

        let deepLink = URL(string: "scrollingo://quiz?source=shield")!

        return ShieldContent(
            title: title,
            subtitle: subtitle,
            primaryButtonLabel: primaryBtn,
            secondaryButtonLabel: secondaryBtn,
            deepLinkURL: deepLink
        )
    }

    #if canImport(ManagedSettingsUI)
    /// Tạo đối tượng ShieldConfiguration chính thức của Apple ManagedSettingsUI
    public func makeSystemShieldConfiguration(
        appName: String? = nil,
        remainingEmergencyUses: Int = 2
    ) -> ShieldConfiguration {
        let content = makeShieldContent(appName: appName, remainingEmergencyUses: remainingEmergencyUses)

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(Theme.Colors.navy),
            title: ShieldConfiguration.Label(text: content.title, color: .white),
            subtitle: ShieldConfiguration.Label(text: content.subtitle, color: UIColor(Color(hex: 0x94A3B8))),
            primaryButtonLabel: ShieldConfiguration.Label(text: content.primaryButtonLabel, color: UIColor(Theme.Colors.navy)),
            primaryButtonBackgroundColor: UIColor(Theme.Colors.mamLeaf),
            secondaryButtonLabel: content.secondaryButtonLabel.map {
                ShieldConfiguration.Label(text: $0, color: UIColor(Color(hex: 0xEF4444)))
            }
        )
    }
    #endif
}
