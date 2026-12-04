import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Scrollingo Unified SF Symbols Icon System (§7.2)
// Đồng nhất toàn bộ icon giao diện theo Apple HIG (SF Symbols sạch, nét đều, không khối 3D dày),
// giữ nguyên nhân vật Mèo Cam (`ScrollingoLogoBadge` & `ScrollingoMascotView`) làm bản sắc thương hiệu.

private enum ScrollingoIconPalette {
    static let green = Color(red: 0x16 / 255.0, green: 0xA3 / 255.0, blue: 0x4A / 255.0)
    static let blue = Color(red: 0x1D / 255.0, green: 0x6B / 255.0, blue: 0xFF / 255.0)
    static let sky = Color(red: 0x02 / 255.0, green: 0x84 / 255.0, blue: 0xC7 / 255.0)
    static let orange = Color(red: 0xF9 / 255.0, green: 0x73 / 255.0, blue: 0x16 / 255.0)
    static let gold = Color(red: 0xD9 / 255.0, green: 0x77 / 255.0, blue: 0x06 / 255.0)
    static let purple = Color(red: 0x7C / 255.0, green: 0x3A / 255.0, blue: 0xED / 255.0)
    static let red = Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0)
    static let pink = Color(red: 0xEC / 255.0, green: 0x48 / 255.0, blue: 0x99 / 255.0)
    static let slateMuted = Color(red: 0x64 / 255.0, green: 0x74 / 255.0, blue: 0x8B / 255.0)
}

/// Khung badge icon phẳng, gọn gàng kiểu Apple HIG (thay thế khối 3D dày cũ).
public struct ScrollingoTactileBlock<Content: View>: View {
    public let color: Color
    public let depthColor: Color
    public var size: CGFloat
    public var cornerRadiusRatio: CGFloat
    public var depthHeight: CGFloat
    public var isCircle: Bool
    @ViewBuilder public let content: () -> Content

    public init(
        color: Color,
        depthColor: Color,
        size: CGFloat = 36,
        cornerRadiusRatio: CGFloat = 0.28,
        depthHeight: CGFloat = 0,
        isCircle: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.color = color
        self.depthColor = depthColor
        self.size = size
        self.cornerRadiusRatio = cornerRadiusRatio
        self.depthHeight = depthHeight
        self.isCircle = isCircle
        self.content = content
    }

    public var body: some View {
        let radius = isCircle ? size * 0.5 : size * cornerRadiusRatio
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(color)
                .frame(width: size, height: size)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                }

            content()
        }
    }
}

// MARK: - 1. Tab Bar Icons (SF Symbols sạch, rõ trạng thái chọn / chưa chọn)

public enum ScrollingoTabKind: Sendable {
    case home
    case practice
    case limits
    case settings
}

public struct ScrollingoTabIcon: View {
    public let tabKind: ScrollingoTabKind
    public let isSelected: Bool
    public var size: CGFloat = 24

    public init(tabKind: ScrollingoTabKind, isSelected: Bool, size: CGFloat = 24) {
        self.tabKind = tabKind
        self.isSelected = isSelected
        self.size = size
    }

    private var symbolName: String {
        switch tabKind {
        case .home:
            return isSelected ? "house.fill" : "house"
        case .practice:
            return isSelected ? "bolt.circle.fill" : "bolt.circle"
        case .limits:
            return isSelected ? "shield.fill" : "shield"
        case .settings:
            return isSelected ? "gearshape.fill" : "gearshape"
        }
    }

    public var body: some View {
        Image(systemName: symbolName)
            .resizable()
            .scaledToFit()
            .fontWeight(isSelected ? .semibold : .medium)
            .foregroundStyle(isSelected ? ScrollingoIconPalette.blue : ScrollingoIconPalette.slateMuted)
            .frame(width: min(22, size * 0.78), height: min(22, size * 0.78))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - 2. 4 Memory Level Stages (SF Symbols nhẹ nhàng, phân biệt màu rõ ràng)

public struct ScrollingoMemoryStageIcon: View {
    public let stage: Int
    public var size: CGFloat = 38

    public init(stage: Int, size: CGFloat = 38) {
        self.stage = stage
        self.size = size
    }

    private var descriptor: (symbol: String, color: Color) {
        switch stage {
        case 0:
            return ("leaf.fill", ScrollingoIconPalette.sky)
        case 1:
            return ("lightbulb.fill", ScrollingoIconPalette.gold)
        case 2:
            return ("checkmark.shield.fill", ScrollingoIconPalette.green)
        default:
            return ("crown.fill", ScrollingoIconPalette.purple)
        }
    }

    public var body: some View {
        let info = descriptor
        let radius = max(6, size * 0.28)
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(info.color.opacity(0.14))
                .frame(width: size, height: size)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(info.color.opacity(0.24), lineWidth: 1)
                }

            Image(systemName: info.symbol)
                .resizable()
                .scaledToFit()
                .fontWeight(.semibold)
                .foregroundStyle(info.color)
                .frame(width: size * 0.48, height: size * 0.48)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 3. Practice Skill Badges (SF Symbols trên nền tint chuẩn iOS)

public enum ScrollingoPracticeSkillKind: Sendable {
    case mistakes
    case flashcards
    case listening
    case speaking
    case audioRadio
}

public struct ScrollingoPracticeSkillBadge: View {
    public let kind: ScrollingoPracticeSkillKind
    public var size: CGFloat = 46

    public init(kind: ScrollingoPracticeSkillKind, size: CGFloat = 46) {
        self.kind = kind
        self.size = size
    }

    private var descriptor: (symbol: String, color: Color) {
        switch kind {
        case .mistakes:
            return ("arrow.counterclockwise.circle.fill", ScrollingoIconPalette.orange)
        case .flashcards:
            return ("rectangle.on.rectangle.angled", ScrollingoIconPalette.blue)
        case .listening:
            return ("headphones", ScrollingoIconPalette.blue)
        case .speaking:
            return ("mic.fill", ScrollingoIconPalette.green)
        case .audioRadio:
            return ("dot.radiowaves.left.and.right", ScrollingoIconPalette.pink)
        }
    }

    public var body: some View {
        let info = descriptor
        let radius = max(10, size * 0.26)
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(info.color.opacity(0.14))
                .frame(width: size, height: size)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(info.color.opacity(0.24), lineWidth: 1)
                }

            Image(systemName: info.symbol)
                .resizable()
                .scaledToFit()
                .fontWeight(.semibold)
                .foregroundStyle(info.color)
                .frame(width: size * 0.46, height: size * 0.46)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 4. Gamification & Control Icons (Flame, Freeze, Target, Speaker)

public struct ScrollingoFlameIcon: View {
    public var isFrozen: Bool = false
    public var size: CGFloat = 18

    public init(isFrozen: Bool = false, size: CGFloat = 18) {
        self.isFrozen = isFrozen
        self.size = size
    }

    public var body: some View {
        Image(systemName: isFrozen ? "snowflake" : "flame.fill")
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(isFrozen ? ScrollingoIconPalette.sky : ScrollingoIconPalette.orange)
            .frame(width: size * 0.88, height: size * 0.88)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

public struct ScrollingoTargetIcon: View {
    public var isCompleted: Bool = false
    public var size: CGFloat = 18

    public init(isCompleted: Bool = false, size: CGFloat = 18) {
        self.isCompleted = isCompleted
        self.size = size
    }

    public var body: some View {
        Image(systemName: isCompleted ? "checkmark.circle.fill" : "target")
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(isCompleted ? ScrollingoIconPalette.green : ScrollingoIconPalette.blue)
            .frame(width: size * 0.88, height: size * 0.88)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

public struct ScrollingoSpeakerIcon: View {
    public var isSpeaking: Bool = false
    public var size: CGFloat = 18
    public var primaryColor: Color = Color(red: 0x1D / 255.0, green: 0x6B / 255.0, blue: 0xFF / 255.0)
    public var waveColor: Color? = nil

    public init(
        isSpeaking: Bool = false,
        size: CGFloat = 18,
        primaryColor: Color = Color(red: 0x1D / 255.0, green: 0x6B / 255.0, blue: 0xFF / 255.0),
        waveColor: Color? = nil
    ) {
        self.isSpeaking = isSpeaking
        self.size = size
        self.primaryColor = primaryColor
        self.waveColor = waveColor
    }

    public var body: some View {
        Image(systemName: isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(primaryColor)
            .frame(width: size * 0.86, height: size * 0.86)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - 5. Inline SF Symbols Helper

/// Icon chuẩn hóa bằng SF Symbols sạch, hỗ trợ Dynamic Scale và nhất quán kích thước nội dòng.
public struct ScrollingoInlineIcon: View {
    public let systemName: String
    public var size: CGFloat = 16
    public var color: Color = .primary
    public var accentColor: Color? = nil

    public init(
        _ systemName: String,
        size: CGFloat = 16,
        color: Color = .primary,
        accentColor: Color? = nil
    ) {
        self.systemName = systemName
        self.size = size
        self.color = color
        self.accentColor = accentColor
    }

    public var body: some View {
        ScrollingoVectorGlyph(
            systemName: systemName,
            size: size,
            primaryColor: color,
            accentColor: accentColor ?? color
        )
        .accessibilityHidden(true)
    }
}

public struct ScrollingoVectorGlyph: View {
    public let systemName: String
    public var size: CGFloat = 18
    public var primaryColor: Color = .primary
    public var accentColor: Color = .primary

    public init(
        systemName: String,
        size: CGFloat = 18,
        primaryColor: Color = .white,
        accentColor: Color = Color(red: 0xFF / 255.0, green: 0xC8 / 255.0, blue: 0x00 / 255.0)
    ) {
        self.systemName = systemName
        self.size = size
        self.primaryColor = primaryColor
        self.accentColor = accentColor
    }

    public static func supportsGlyph(_ name: String) -> Bool {
        #if canImport(UIKit)
        if UIImage(systemName: name) != nil {
            return true
        }
        #endif
        return supportedKeys.contains(name)
    }

    private static let supportedKeys: Set<String> = [
        "flame.fill", "flame.circle.fill", "snowflake", "target", "sun.max.fill", "wind",
        "sparkles", "sparkles.rectangle.stack.fill", "star.fill", "star.circle.fill",
        "crown.fill", "heart.fill", "heart", "bolt.heart.fill", "bolt.heart",
        "bolt.fill", "bolt.circle.fill", "gift.fill", "rosette", "flag.fill", "sportscourt.fill",
        "speaker.wave.2.fill", "speaker.wave.1.fill", "speaker.slash.fill",
        "waveform", "waveform.circle.fill", "mic.fill", "headphones", "music.note",
        "play.fill", "play.circle", "pause.fill", "pause.circle",
        "stop.fill", "backward.fill", "forward.fill",
        "tortoise.fill", "hare.fill",
        "arrow.left", "arrow.right", "arrow.up", "arrow.down",
        "arrow.left.arrow.right", "arrow.up.arrow.down",
        "arrow.up.arrow.down.circle.fill", "arrow.up.circle.fill",
        "arrow.uturn.backward", "arrow.counterclockwise", "rotate.right",
        "arrow.triangle.2.circlepath", "arrow.clockwise",
        "chevron.left", "chevron.right", "chevron.up", "chevron.down",
        "point.topleft.down.curvedto.point.bottomright.up", "shuffle",
        "line.3.horizontal", "line.3.horizontal.decrease.circle",
        "slider.horizontal.3", "ellipsis", "ellipsis.circle",
        "checkmark", "checkmark.circle.fill", "checkmark.seal.fill",
        "checkmark.square.fill", "checkmark.shield.fill", "checkmark.bubble.fill",
        "xmark", "xmark.circle.fill", "plus", "plus.circle.fill",
        "minus.circle", "minus.circle.fill", "circle", "square",
        "magnifyingglass", "minus.magnifyingglass", "plus.magnifyingglass", "sparkle.magnifyingglass",
        "info.circle", "info.circle.fill",
        "exclamationmark.circle.fill", "exclamationmark.triangle.fill", "clock.badge.exclamationmark.fill",
        "eye.fill", "eye.slash", "eye.slash.fill",
        "pencil", "pencil.and.ruler.fill", "paintbrush.fill", "swatchpalette.fill",
        "trash", "trash.fill", "checklist",
        "camera.fill", "photo.on.rectangle.angled", "paperplane.fill", "square.and.arrow.up.fill",
        "icloud", "icloud.fill", "circle.lefthalf.filled",
        "shield.checkered", "shield.slash.fill", "shield.lefthalf.filled",
        "lock.shield.fill", "lock.fill", "lock.open.fill", "lock.rotation",
        "hourglass", "hourglass.badge.plus", "timer", "stopwatch.fill", "clock.fill",
        "bell.fill", "bell.badge.fill", "calendar.badge.plus", "calendar.badge.checkmark", "calendar.circle.fill",
        "apps.iphone", "apps.iphone.badge.plus", "app.badge.checkmark",
        "iphone.radiowaves.left.and.right",
        "key.fill", "at", "at.badge.plus", "envelope.fill",
        "person.fill", "person.2.fill", "person.crop.circle", "person.badge.plus",
        "person.3.fill", "person.badge.shield.checkmark.fill",
        "rectangle.portrait.and.arrow.right",
        "hand.raised.fill", "hand.thumbsup.fill", "face.smiling.inverse",
        "gearshape.fill", "house.fill", "cat.fill",
        "book.closed.fill", "text.book.closed.fill", "books.vertical", "books.vertical.fill",
        "doc.text.fill", "doc.plaintext.fill", "folder", "folder.fill", "folder.badge.plus",
        "character.book.closed", "textformat.abc", "text.quote",
        "quote.bubble", "text.bubble", "text.bubble.fill", "bubble.left.and.bubble.right.fill",
        "list.bullet.rectangle.portrait.fill", "keyboard.fill",
        "graduationcap.fill", "briefcase.fill", "laptopcomputer", "cpu.fill",
        "safari.fill", "airplane", "airplane.departure", "airplane.circle.fill", "tram.fill", "car.fill", "parkingsign.circle.fill",
        "chart.bar.fill", "chart.pie.fill", "chart.line.uptrend.xyaxis",
        "building.2.fill", "building.2.crop.circle.fill", "building.columns.fill", "house.and.flag.fill",
        "scalemass.fill", "theatermasks.fill", "leaf.fill", "leaf.circle.fill", "tree.fill",
        "figure.2.and.child.holdinghands", "fork.knife.circle.fill",
        "globe.americas.fill", "globe.asia.australia.fill",
        "heart.text.square.fill", "megaphone.fill", "water.waves",
        "banknote.fill", "dollarsign.circle.fill", "ticket.fill", "figure.walk.motion", "figure.run.circle.fill", "atom"
    ]

    public var body: some View {
        Image(systemName: systemName)
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(primaryColor)
            .frame(width: max(10, size * 0.92), height: max(10, size * 0.92))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
