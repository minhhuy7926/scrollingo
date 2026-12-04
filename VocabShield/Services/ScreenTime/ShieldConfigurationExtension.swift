import Foundation
import ManagedSettings
import ManagedSettingsUI
import UIKit

/// ShieldConfigurationDataSource cho Scrollingo (V8.0 §4)
/// Hiển thị màn hình chặn mang thương hiệu Midnight Indigo & Champagne Gold với nút "Bắt đầu học"
open class ScrollingoShieldConfigurationDataSource: ShieldConfigurationDataSource {
    public static let brandDisplayName = "Scrollingo"

    public override init() {
        super.init()
    }

    open override func configuration(shielding application: Application) -> ShieldConfiguration {
        return makeConfiguration(for: application)
    }

    open override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        return makeConfiguration(for: application)
    }

    open override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        let domain = webDomain.domain ?? "trang web này"
        SharedScreenTimeStore.shared.recordEvent(
            name: "SHIELD_CONFIGURATION_REQUESTED",
            details: "webDomain=\(domain)"
        )
        return buildShieldConfiguration(appName: domain)
    }

    open override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        let domain = webDomain.domain ?? "trang web này"
        SharedScreenTimeStore.shared.recordEvent(
            name: "SHIELD_CONFIGURATION_REQUESTED",
            details: "webDomainInCategory=\(domain)"
        )
        return buildShieldConfiguration(appName: domain)
    }

    private func makeConfiguration(for application: Application) -> ShieldConfiguration {
        let shared = SharedScreenTimeStore.shared
        var displayName = application.localizedDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if let token = application.token,
           let tokenData = try? PropertyListEncoder().encode(token) {
            let tokenRef = SharedScreenTimeStore.shortHash(tokenData)
            if let matched = shared.findTarget(forTokenData: tokenData) {
                if displayName.isEmpty {
                    let candidate = matched.target.appDisplayName
                    displayName = (candidate.isEmpty || candidate == "Ứng dụng được bảo vệ" || candidate == "Ứng dụng đã chọn") ? "ứng dụng này" : candidate
                }
                shared.upsertPendingChallenge(
                    ruleID: matched.target.ruleID,
                    tokenData: tokenData,
                    appDisplayName: displayName,
                    monitoringEventID: matched.eventName,
                    requiredQuestionCount: shared.shieldQuizQuestionCount,
                    rewardDurationSeconds: matched.target.rewardSeconds
                )
            } else {
                if displayName.isEmpty { displayName = "ứng dụng này" }
                shared.upsertPendingChallenge(
                    ruleID: "token-\(tokenRef)",
                    tokenData: tokenData,
                    appDisplayName: displayName,
                    monitoringEventID: "shield.direct.\(tokenRef)",
                    requiredQuestionCount: shared.shieldQuizQuestionCount,
                    rewardDurationSeconds: 2400
                )
            }
            shared.recordEvent(
                name: "SHIELD_CONFIGURATION_REQUESTED",
                details: "app=\(displayName) tokenRef=\(tokenRef)"
            )
        } else {
            if displayName.isEmpty { displayName = "ứng dụng này" }
            shared.recordEvent(
                name: "SHIELD_CONFIGURATION_REQUESTED",
                details: "app=\(displayName) tokenRef=none"
            )
        }

        return buildShieldConfiguration(appName: displayName)
    }

    public func buildShieldConfiguration(appName: String) -> ShieldConfiguration {
        let prepBlueDeep   = UIColor(red: 19/255, green: 52/255, blue: 122/255, alpha: 1.0)   // #13347A
        let warmCatAmber   = UIColor(red: 255/255, green: 184/255, blue: 77/255, alpha: 1.0)  // #FFB84D
        let learningGreen  = UIColor(red: 88/255, green: 204/255, blue: 2/255, alpha: 1.0)    // #58CC02
        let crispWhite     = UIColor(red: 248/255, green: 250/255, blue: 252/255, alpha: 1.0) // #F8FAFC
        let brandIndigo    = UIColor(red: 29/255, green: 27/255, blue: 73/255, alpha: 1.0)
        let brandGold      = UIColor(red: 212/255, green: 175/255, blue: 55/255, alpha: 1.0)

        let requiredCount = SharedScreenTimeStore.shared.shieldQuizQuestionCount

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: prepBlueDeep,
            icon: Self.makeBrandedShieldIcon(indigo: brandIndigo, gold: brandGold, ivory: crispWhite),
            title: ShieldConfiguration.Label(
                text: "Scrollingo — ĐẾN GIỜ HỌC RỒI!",
                color: warmCatAmber
            ),
            subtitle: ShieldConfiguration.Label(
                text: "Hoàn thành \(requiredCount) từ vựng để tiếp tục.",
                color: crispWhite
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "Bắt đầu học",
                color: .white
            ),
            primaryButtonBackgroundColor: learningGreen,
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Đóng",
                color: crispWhite.withAlphaComponent(0.82)
            )
        )
    }

    /// Tạo icon thương hiệu Mèo Cam Scrollingo (Prep Blue Cobalt & Orange Cat V37.0/V42.0) trực tiếp trong bộ nhớ của Extension
    /// để đảm bảo `icon` không bao giờ nil và hiển thị đúng logo Mèo Cam mới thay cho logo khiên cũ.
    private static func makeBrandedShieldIcon(indigo: UIColor, gold: UIColor, ivory: UIColor) -> UIImage {
        return ScrollingoBrandIconRenderer.makeOrangeCatLogoImage(
            size: CGSize(width: 96, height: 96),
            cornerRadius: 24
        )
    }
}

public typealias VocabShieldConfigurationDataSource = ScrollingoShieldConfigurationDataSource
