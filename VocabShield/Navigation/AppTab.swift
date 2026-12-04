import SwiftUI

/// Cấu trúc 4 Tab rõ ràng cho Scrollingo:
/// Trang chủ (Lộ trình & Bộ từ) · Luyện tập (Rèn kỹ năng riêng) · Giới hạn (Lá chắn tập trung) · Cài đặt.
public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case home
    case practice
    case limits
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .home:     return "Trang chủ"
        case .practice: return "Luyện tập"
        case .limits:   return "Giới hạn"
        case .settings: return "Cài đặt"
        }
    }

    public var iconName: String {
        switch self {
        case .home:     return "house.fill"
        case .practice: return "bolt.heart.fill"
        case .limits:   return "hourglass"
        case .settings: return "gearshape.fill"
        }
    }

    public var activeIconName: String {
        switch self {
        case .home:     return "house.fill"
        case .practice: return "bolt.heart.fill"
        case .limits:   return "shield.lefthalf.filled"
        case .settings: return "gearshape.fill"
        }
    }

    public var inactiveIconName: String {
        switch self {
        case .home:     return "house"
        case .practice: return "bolt.heart"
        case .limits:   return "shield"
        case .settings: return "gearshape"
        }
    }
}
