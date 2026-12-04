import SwiftUI

/// Scrollingo Design System — PrepVocab × Duolingo EdTech (Tactile 3D, High Contrast, Bright & Joyful)
/// Primary Cobalt: #1D6BFF (Depth #1250C8) · Duolingo Green: #58CC02 (Depth #46A302) · Scrollingo Cat Orange: #FF9600
public enum Theme {

    // MARK: - Color Tokens
    public enum Colors {
        // --- PrepVocab × Duolingo Signature Colors ---
        /// Duolingo Vibrant Leaf Green (#58CC02)
        public static let learningGreen = Color(hex: 0x58CC02)
        public static let learningGreenDepth = Color(hex: 0x46A302)
        public static var learningGreenTint: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x16 / 255.0, green: 0x33 / 255.0, blue: 0x14 / 255.0, alpha: 1)
                    : UIColor(red: 0xE8 / 255.0, green: 0xFB / 255.0, blue: 0xD5 / 255.0, alpha: 1)
            })
        }

        /// PrepVocab Vibrant Cobalt Blue (#1D6BFF)
        public static let prepBlue = Color(hex: 0x1D6BFF)
        public static let prepBlueDepth = Color(hex: 0x1250C8)
        public static var prepBlueTint: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x17 / 255.0, green: 0x2A / 255.0, blue: 0x4D / 255.0, alpha: 1)
                    : UIColor(red: 0xEA / 255.0, green: 0xF2 / 255.0, blue: 0xFF / 255.0, alpha: 1)
            })
        }

        /// Scrollingo Orange Cat & Streak Flame (#FF9600)
        public static let streakOrange = Color(hex: 0xFF9600)
        public static let streakOrangeDepth = Color(hex: 0xCC7800)
        public static var streakOrangeTint: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x3A / 255.0, green: 0x27 / 255.0, blue: 0x11 / 255.0, alpha: 1)
                    : UIColor(red: 0xFF / 255.0, green: 0xF4 / 255.0, blue: 0xE0 / 255.0, alpha: 1)
            })
        }

        /// Coral Error (#FF4B4B)
        public static let coralRed = Color(hex: 0xFF4B4B)
        public static let coralRedDepth = Color(hex: 0xD33131)
        public static var coralRedTint: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x3A / 255.0, green: 0x15 / 255.0, blue: 0x1A / 255.0, alpha: 1)
                    : UIColor(red: 0xFF / 255.0, green: 0xDF / 255.0, blue: 0xE0 / 255.0, alpha: 1)
            })
        }

        /// Tactile 3D raised bottom border lip for cards & secondary buttons
        public static var tactileBorderBottom: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x0B / 255.0, green: 0x12 / 255.0, blue: 0x20 / 255.0, alpha: 1)
                    : UIColor(red: 0xCB / 255.0, green: 0xD5 / 255.0, blue: 0xE1 / 255.0, alpha: 1)
            })
        }

        // --- Core Brand (Harmonized with EdTech System) ---
        public static let midnightIndigo = Color(hex: 0x1E293B)
        public static let royalViolet    = prepBlue
        public static let champagneGold  = streakOrange

        // --- Supporting Neutrals ---
        public static let ivoryWhite     = Color.white
        public static let deepMidnight   = Color(hex: 0x111827)
        public static let mutedLavender  = Color(hex: 0x64748B)

        // --- Functional Accents ---
        public static let emeraldSuccess = learningGreen
        public static let amberWarning   = streakOrange
        public static let softRedError   = coralRed

        // --- Semantic Adaptations (Bright Crisp Alabaster Light + Clean Slate Dark) ---
        public static var background: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x11 / 255.0, green: 0x18 / 255.0, blue: 0x27 / 255.0, alpha: 1)
                    : UIColor(red: 0xF4 / 255.0, green: 0xF7 / 255.0, blue: 0xFB / 255.0, alpha: 1)
            })
        }

        public static var surface: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x1E / 255.0, green: 0x29 / 255.0, blue: 0x3B / 255.0, alpha: 1)
                    : UIColor.white
            })
        }

        public static var cardBorder: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x33 / 255.0, green: 0x41 / 255.0, blue: 0x55 / 255.0, alpha: 1)
                    : UIColor(red: 0xDD / 255.0, green: 0xE5 / 255.0, blue: 0xF0 / 255.0, alpha: 1)
            })
        }

        public static var adaptivePrimaryText: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0xF8 / 255.0, green: 0xFA / 255.0, blue: 0xFC / 255.0, alpha: 1)
                    : UIColor(red: 0x0F / 255.0, green: 0x17 / 255.0, blue: 0x2A / 255.0, alpha: 1)
            })
        }

        public static var adaptiveSecondaryText: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x94 / 255.0, green: 0xA3 / 255.0, blue: 0xB8 / 255.0, alpha: 1)
                    : UIColor(red: 0x47 / 255.0, green: 0x55 / 255.0, blue: 0x69 / 255.0, alpha: 1)
            })
        }

        /// Accessible Prep Cobalt link/IPA highlight (#155EEF Light, #60A5FA Dark)
        public static var adaptiveGoldText: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x60 / 255.0, green: 0xA5 / 255.0, blue: 0xFA / 255.0, alpha: 1)
                    : UIColor(red: 0x15 / 255.0, green: 0x5E / 255.0, blue: 0xEF / 255.0, alpha: 1)
            })
        }

        public static var adaptiveTrack: Color {
            Color(uiColor: UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0x29 / 255.0, green: 0x35 / 255.0, blue: 0x48 / 255.0, alpha: 1)
                    : UIColor(red: 0xE6 / 255.0, green: 0xEC / 255.0, blue: 0xF5 / 255.0, alpha: 1)
            })
        }

        // --- 4 Memory Level Semantic Colors (V18.0 §2.2: Cyan / Blue / Green / Purple) ---
        public static let memoryNewWord  = Color(hex: 0x0EA5E9) // Cyan
        public static let memoryFamiliar = Color(hex: 0x2563EB) // Blue
        public static let memorySolid    = Color(hex: 0x16A34A) // Green
        public static let memoryMastered = Color(hex: 0x8B5CF6) // Purple

        /// Đảm bảo màu nhận diện của Collection (kể cả màu tối như Obsidian 18181B) luôn nổi bật trong cả Light Mode lẫn Dark Mode
        public static func adaptiveAccent(fromHex hex: String) -> Color {
            let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted).uppercased()
            let val = UInt32(clean, radix: 16) ?? 0xD7B98E
            let r = CGFloat((val >> 16) & 0xFF) / 255.0
            let g = CGFloat((val >> 8) & 0xFF) / 255.0
            let b = CGFloat(val & 0xFF) / 255.0
            let luminance = (0.299 * r + 0.587 * g + 0.114 * b)
            return Color(uiColor: UIColor { trait in
                if trait.userInterfaceStyle == .dark && luminance < 0.35 {
                    return UIColor(red: 0xD7 / 255.0, green: 0xB9 / 255.0, blue: 0x8E / 255.0, alpha: 1)
                }
                return UIColor(red: r, green: g, blue: b, alpha: 1)
            })
        }

        // --- Compatibility Aliases for smoothly preserving existing modules ---
        public static let navy       = midnightIndigo
        public static let coral      = Color(hex: 0xE8667A)
        public static let green      = emeraldSuccess
        public static let lavender   = mutedLavender
        public static let card       = Color.white
        public static let success    = emeraldSuccess
        public static let warning    = amberWarning
        public static let error      = softRedError
        public static let mamLeaf    = champagneGold
        public static let mamBody    = Color(hex: 0x2C9B84)
        public static let mamShield  = champagneGold
        public static let mamBlush   = Color(hex: 0xE8667A)
        public static let mamStroke  = midnightIndigo

        public static let stageNew      = Color(hex: 0x38BDF8)
        public static let stageFamiliar = Color(hex: 0x818CF8)
        public static let stageSolid    = emeraldSuccess
        public static let stageMastered = champagneGold

        public static let iconYellow  = Color(hex: 0xFDE68A)
        public static let iconCyan    = Color(hex: 0xBAE6FD)
        public static let iconPurple  = Color(hex: 0xDDD6FE)
        public static let iconGreen   = Color(hex: 0xBBF7D0)
        public static let iconCoral   = Color(hex: 0xFECACA)
        public static let divider     = Color(hex: 0xE5E7EB).opacity(0.8)
    }

    // MARK: - Typography (V59.2: Be Vietnam Pro 500–800 + NotoSans-Medium IPA & Clock)
    public enum Typography {
        public static let largeTitle = AppTypography.brandIntroTitle
        public static let display    = AppTypography.screenTitle
        public static let title      = AppTypography.sectionHeading
        public static let headline   = AppTypography.primaryMeaning
        public static let body       = AppTypography.usageExplanation
        public static let bodyBold   = AppTypography.exampleTargetWordHighlight
        public static let callout    = AppTypography.exampleTranslation
        public static let caption    = AppTypography.settingsDescription
        public static let tiny       = AppTypography.metadataLabel
        public static let ipa        = AppTypography.ipaText
    }

    // MARK: - Spacing Scale (4, 8, 12, 16, 24, 32)
    public enum Spacing {
        public static let xsmall: CGFloat = 4
        public static let small:  CGFloat = 8
        public static let regular: CGFloat = 12
        public static let medium: CGFloat = 16
        public static let large:  CGFloat = 24
        public static let xlarge: CGFloat = 32

        public static let cornerRadiusSmall:  CGFloat = 12
        public static let cornerRadiusMedium: CGFloat = 18
        public static let cornerRadiusLarge:  CGFloat = 24
    }

    // MARK: - Shadows
    public enum Shadow {
        public static let subtle = (color: Color.black.opacity(0.04), radius: CGFloat(4), y: CGFloat(2))
        public static let card   = (color: Color.black.opacity(0.05), radius: CGFloat(8), y: CGFloat(3))
        public static let goldGlow = (color: Theme.Colors.champagneGold.opacity(0.25), radius: CGFloat(8), y: CGFloat(3))
    }
}

// MARK: - Color Hex Extension
public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

// MARK: - REUSABLE EDTECH DESIGN SYSTEM COMPONENTS (PrepVocab × Duolingo)

/// Nút bấm chuẩn Scrollingo: phẳng, bo tròn hiện đại, viền nhẹ nếu cần và phản hồi nhấn mượt (không đáy 3D dày)
public struct Tactile3DButtonStyle: ButtonStyle {
    public let fillColor: Color
    public let depthColor: Color
    public let borderColor: Color?
    public let cornerRadius: CGFloat
    public let depthHeight: CGFloat

    public init(
        fillColor: Color,
        depthColor: Color,
        borderColor: Color? = nil,
        cornerRadius: CGFloat = 14,
        depthHeight: CGFloat = 0
    ) {
        self.fillColor = fillColor
        self.depthColor = depthColor
        self.borderColor = borderColor
        self.cornerRadius = cornerRadius
        self.depthHeight = depthHeight
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fillColor)
            )
            .overlay {
                if let borderColor {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(borderColor, lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

/// Thanh tiến độ dày bo tròn có vệt bóng nhẹ phía trên theo phong cách Duolingo
public struct GlossyProgressBar: View {
    public let progress: Double
    public var fillColor: Color = Theme.Colors.learningGreen
    public var trackColor: Color = Theme.Colors.adaptiveTrack
    public var height: CGFloat = 12

    public init(
        progress: Double,
        fillColor: Color = Theme.Colors.learningGreen,
        trackColor: Color = Theme.Colors.adaptiveTrack,
        height: CGFloat = 12
    ) {
        self.progress = progress
        self.fillColor = fillColor
        self.trackColor = trackColor
        self.height = height
    }

    private var clampedProgress: Double {
        max(0, min(1, progress))
    }

    public var body: some View {
        GeometryReader { geo in
            let fillWidth = max(0, min(geo.size.width, geo.size.width * CGFloat(clampedProgress)))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)

                if fillWidth > 0 {
                    Capsule()
                        .fill(fillColor)
                        .frame(width: max(height * 0.85, fillWidth))
                        .overlay(alignment: .top) {
                            if clampedProgress > 0.04 {
                                Capsule()
                                    .fill(Color.white.opacity(0.32))
                                    .frame(height: max(2.5, height * 0.28))
                                    .padding(.horizontal, max(4, height * 0.35))
                                    .padding(.top, max(1.5, height * 0.16))
                            }
                        }
                }
            }
            .animation(.easeOut(duration: 0.24), value: clampedProgress)
        }
        .frame(height: height)
    }
}

/// Huy hiệu biểu tượng nổi 3D đồng bộ phong cách PrepVocab × Duolingo
public struct TactileIconBadge: View {
    public let systemName: String
    public let color: Color
    public let depthColor: Color
    public var size: CGFloat = 36
    public var iconScale: CGFloat = 0.46
    public var cornerRadiusRatio: CGFloat = 0.30
    public var depthHeight: CGFloat = 3
    public var isCircle: Bool = false

    public init(
        systemName: String,
        color: Color,
        depthColor: Color? = nil,
        size: CGFloat = 36,
        iconScale: CGFloat = 0.46,
        cornerRadiusRatio: CGFloat = 0.30,
        depthHeight: CGFloat = 3,
        isCircle: Bool = false
    ) {
        self.systemName = systemName
        self.color = color
        self.depthColor = depthColor ?? Self.depth(for: color)
        self.size = size
        self.iconScale = iconScale
        self.cornerRadiusRatio = cornerRadiusRatio
        self.depthHeight = depthHeight
        self.isCircle = isCircle
    }

    public static func depth(for color: Color) -> Color {
        if color == Theme.Colors.learningGreen { return Theme.Colors.learningGreenDepth }
        if color == Theme.Colors.prepBlue { return Theme.Colors.prepBlueDepth }
        if color == Theme.Colors.streakOrange { return Theme.Colors.streakOrangeDepth }
        if color == Theme.Colors.coralRed { return Theme.Colors.coralRedDepth }
        if color == Theme.Colors.memoryNewWord { return Color(hex: 0x0284C7) }
        if color == Theme.Colors.memoryFamiliar { return Theme.Colors.prepBlueDepth }
        if color == Theme.Colors.memorySolid { return Theme.Colors.learningGreenDepth }
        if color == Theme.Colors.memoryMastered { return Color(hex: 0x6D28D9) }

        let baseUIColor = UIColor(color)
        return Color(uiColor: UIColor { trait in
            let resolved = baseUIColor.resolvedColor(with: trait)
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            if resolved.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
                return UIColor(hue: h, saturation: min(1, s * 1.08), brightness: max(0.18, b * 0.74), alpha: a)
            }
            return UIColor(red: 0x33 / 255.0, green: 0x41 / 255.0, blue: 0x55 / 255.0, alpha: 1)
        })
    }

    public var body: some View {
        let radius = isCircle ? size * 0.5 : size * cornerRadiusRatio
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(color.opacity(0.14))
                .frame(width: size, height: size)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(color.opacity(0.24), lineWidth: 1)
                }

            ScrollingoInlineIcon(
                systemName,
                size: size * max(0.42, iconScale),
                color: color
            )
        }
        .accessibilityHidden(true)
    }
}

/// 4 huy hiệu cấp độ ghi nhớ vector 2.5D lấy cảm hứng phong cách Duolingo (mầm non · bóng đèn · khiên tích · vương miện)
public struct MemoryLevelBadgeView: View {
    public let level: WordMemoryLevel
    public var size: CGFloat = 38

    public init(level: WordMemoryLevel, size: CGFloat = 38) {
        self.level = level
        self.size = size
    }

    private var stageIndex: Int {
        switch level {
        case .newWord: return 0
        case .familiar: return 1
        case .solid: return 2
        case .mastered: return 3
        }
    }

    public var body: some View {
        ScrollingoMemoryStageIcon(stage: stageIndex, size: size)
    }
}

// MARK: 1. PrimaryButton
public struct PrimaryButton: View {
    public let title: String
    public let icon: String?
    public let isLoading: Bool
    public let action: () -> Void

    public init(
        title: String,
        icon: String? = nil,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.isLoading = isLoading
        self.action = action
    }

    public static func isHapticFeedbackEnabled(defaults: UserDefaults = .standard) -> Bool {
        (defaults.object(forKey: "hapticFeedbackEnabled") as? Bool) ?? true
    }

    public var body: some View {
        Button(action: {
            if Self.isHapticFeedbackEnabled() {
                let impact = UIImpactFeedbackGenerator(style: .medium)
                impact.impactOccurred()
            }
            action()
        }) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    if let icon = icon {
                        ScrollingoInlineIcon(
                            icon,
                            size: 16,
                            color: .white,
                            accentColor: Color(hex: 0xFFC800)
                        )
                    }
                    Text(title)
                        .font(AppTypography.primaryButton)
                        .multilineTextAlignment(.center)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(
            Tactile3DButtonStyle(
                fillColor: Theme.Colors.prepBlue,
                depthColor: Theme.Colors.prepBlueDepth,
                cornerRadius: 16,
                depthHeight: 4
            )
        )
        .disabled(isLoading)
    }
}

// MARK: 3. AppCard
public struct AppCard<Content: View>: View {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(Theme.Spacing.medium)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.Colors.cardBorder.opacity(0.9), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

// MARK: 8. EmptyStateView
public struct EmptyStateView: View {
    public let icon: String
    public let title: String
    public let message: String
    public let actionTitle: String?
    public let action: (() -> Void)?

    public init(
        icon: String = "books.vertical",
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: Theme.Spacing.regular) {
            TactileIconBadge(
                systemName: icon,
                color: Theme.Colors.prepBlue,
                depthColor: Theme.Colors.prepBlueDepth,
                size: 64,
                iconScale: 0.45,
                depthHeight: 4
            )
            .padding(.bottom, 4)

            Text(title)
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .multilineTextAlignment(.center)

            Text(message)
                .font(AppTypography.errorOrEmptyState)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(AppTypography.readingLineSpacing)
                .padding(.horizontal, Theme.Spacing.large)

            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .frame(minHeight: 44)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.prepBlue,
                        depthColor: Theme.Colors.prepBlueDepth,
                        cornerRadius: 22,
                        depthHeight: 3.5
                    )
                )
                .padding(.top, 8)
            }
        }
        .padding(.vertical, Theme.Spacing.xlarge)
        .frame(maxWidth: .infinity)
    }
}

// MARK: 13. SearchField
public struct SearchField: View {
    @Binding public var text: String
    public let placeholder: String

    public init(text: Binding<String>, placeholder: String = "Tìm kiếm từ vựng...") {
        self._text = text
        self.placeholder = placeholder
    }

    public var body: some View {
        HStack(spacing: 8) {
            ScrollingoInlineIcon(
                "magnifyingglass",
                size: 16,
                color: Theme.Colors.mutedLavender
            )

            TextField(placeholder, text: $text)
                .font(AppTypography.textInputAndSearch)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .autocorrectionDisabled()

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    ScrollingoInlineIcon(
                        "xmark.circle.fill",
                        size: 16,
                        color: Theme.Colors.mutedLavender
                    )
                    .frame(minWidth: 32, minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Xóa từ khóa tìm kiếm")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
    }
}

/// Biểu tượng thu gọn Mèo Cam Scrollingo (đồng bộ AppIcon V37.0 mèo cam đáng yêu trên nền xanh Cobalt)
public struct ScrollingoLogoBadge: View {
    public let size: CGFloat
    public init(size: CGFloat = 28) { self.size = size }

    public var body: some View {
        let radius = size * 0.24
        Canvas { context, canvasSize in
            ScrollingoCatArtwork.drawFullBleedBadge(in: &context, size: canvasSize)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 0.75)
        )
        .accessibilityHidden(true)
    }
}

public typealias VocabShieldLogoBadge = ScrollingoLogoBadge

/// Sắc thái biểu cảm của linh vật Mèo Cam Scrollingo theo ngữ cảnh màn hình
public enum ScrollingoMascotMood: String, CaseIterable, Sendable {
    case happy
    case cheering
    case curious
    case proud
    case encouraging
    case listening
}

/// Linh vật Mèo Cam Scrollingo đa biểu cảm (chạm tương tác để bật nảy & phát tiếng vui nhộn)
public struct ScrollingoMascotView: View {
    public let width: CGFloat
    public let mood: ScrollingoMascotMood
    public let interactive: Bool
    public let onTap: (() -> Void)?

    @State private var bounceTrigger: Bool = false

    public init(
        width: CGFloat = 78,
        mood: ScrollingoMascotMood = .happy,
        interactive: Bool = false,
        onTap: (() -> Void)? = nil
    ) {
        self.width = width
        self.mood = mood
        self.interactive = interactive
        self.onTap = onTap
    }

    public var body: some View {
        let height = width * 0.96
        let canvas = Canvas { context, canvasSize in
            ScrollingoCatArtwork.drawStandaloneMascot(in: &context, size: canvasSize, mood: mood)
        }
        .frame(width: width, height: height)
        .shadow(color: Color(hex: 0x0F172A).opacity(0.10), radius: max(1.5, width * 0.03), y: max(1, width * 0.02))
        .rotationEffect(.degrees(bounceTrigger ? 6 : (mood == .curious ? -4 : 0)))
        .scaleEffect(bounceTrigger ? 1.12 : 1.0)
        .accessibilityHidden(true)

        if interactive {
            canvas
                .contentShape(Rectangle())
                .onTapGesture {
                    AudioService.shared.playUISound(.mascotCheer)
                    onTap?()
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) {
                        bounceTrigger = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.65)) {
                            bounceTrigger = false
                        }
                    }
                }
        } else {
            canvas
        }
    }
}

public typealias VocabShieldMascotView = ScrollingoMascotView

/// Vector artwork dùng chung cho AppIcon, `ScrollingoLogoBadge` và `ScrollingoMascotView` (chuẩn hệ tọa độ `0...1024`)
private enum ScrollingoCatArtwork {
    private static func pt(_ x: CGFloat, _ y: CGFloat, scale: CGFloat, offsetX: CGFloat = 0, offsetY: CGFloat = 0) -> CGPoint {
        CGPoint(x: x * scale + offsetX, y: y * scale + offsetY)
    }

    private static func drawSoftTuft(
        in context: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        w: CGFloat,
        h: CGFloat,
        angleDeg: CGFloat,
        scale: CGFloat,
        offsetX: CGFloat = 0,
        offsetY: CGFloat = 0,
        color: Color
    ) {
        context.drawLayer { layer in
            layer.translateBy(x: cx * scale + offsetX, y: cy * scale + offsetY)
            layer.rotate(by: .degrees(angleDeg))
            let sw = w * scale
            let sh = h * scale
            let rect = CGRect(x: -sw / 2, y: -sh / 2, width: sw, height: sh)
            layer.fill(Path(roundedRect: rect, cornerRadius: sw / 2), with: .color(color))
        }
    }

    static func drawFullBleedBadge(in context: inout GraphicsContext, size: CGSize) {
        let s = min(size.width, size.height) / 1024.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { pt(x, y, scale: s) }

        // 1. Nền xanh Prep Blue Cobalt
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x2563EB), Color(hex: 0x164EC9)]),
                startPoint: p(512, 0),
                endPoint: p(512, 1024)
            )
        )

        // 2. Đầu mèo cam mật ong + tai mềm
        var head = Path()
        head.move(to: p(-40, 1060))
        head.addLine(to: p(-40, 500))
        head.addCurve(to: p(192, 122), control1: p(-4, 342), control2: p(92, 154))
        head.addCurve(to: p(382, 214), control1: p(254, 98), control2: p(320, 158))
        head.addQuadCurve(to: p(642, 214), control: p(512, 174))
        head.addCurve(to: p(832, 122), control1: p(704, 158), control2: p(770, 98))
        head.addCurve(to: p(1064, 500), control1: p(932, 154), control2: p(1028, 342))
        head.addLine(to: p(1064, 1060))
        head.closeSubpath()

        context.fill(
            head,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFFB55A), Color(hex: 0xFF9332), Color(hex: 0xF2791D)]),
                startPoint: p(512, 112),
                endPoint: p(512, 820)
            )
        )

        drawInnerEars(in: &context, scale: s)

        context.drawLayer { layer in
            layer.clip(to: head)
            drawForeheadTufts(in: &layer, scale: s)
        }

        // Vùng má/cằm kem mềm mại
        var creamFur = Path()
        creamFur.move(to: p(-40, 742))
        creamFur.addCurve(to: p(340, 632), control1: p(80, 696), control2: p(210, 640))
        creamFur.addCurve(to: p(512, 598), control1: p(410, 626), control2: p(456, 598))
        creamFur.addCurve(to: p(684, 632), control1: p(568, 598), control2: p(614, 626))
        creamFur.addCurve(to: p(1064, 742), control1: p(814, 640), control2: p(944, 696))
        creamFur.addLine(to: p(1064, 1060))
        creamFur.addLine(to: p(-40, 1060))
        creamFur.closeSubpath()

        context.fill(
            creamFur,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFFFDF9), Color(hex: 0xFFF8F0), Color(hex: 0xF3ECE4)]),
                startPoint: p(512, 600),
                endPoint: p(512, 1024)
            )
        )

        drawFacialFeatures(in: &context, scale: s, whiskerSpan: 112)
    }

    static func drawStandaloneMascot(in context: inout GraphicsContext, size: CGSize, mood: ScrollingoMascotMood = .happy) {
        let s = min(size.width / 1024.0, size.height / 980.0)
        let ox = (size.width - 1024.0 * s) / 2.0
        let oy = (size.height - 980.0 * s) / 2.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { pt(x, y - 16, scale: s, offsetX: ox, offsetY: oy) }
        func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * s + ox, y: (y - 16) * s + oy, width: w * s, height: h * s)
        }

        // Tai nghe xanh Cobalt khi ở trạng thái Luyện nghe
        if mood == .listening {
            var band = Path()
            band.move(to: p(118, 430))
            band.addCurve(to: p(894, 430), control1: p(120, 42), control2: p(892, 42))
            context.stroke(band, with: .color(Color(hex: 0x1D6BFF)), style: StrokeStyle(lineWidth: max(2.2, 46 * s), lineCap: .round))
            for cupRect in [r(42, 404, 112, 210), r(870, 404, 112, 210)] {
                let cup = Path(roundedRect: cupRect, cornerRadius: 48 * s)
                context.fill(cup, with: .color(Color(hex: 0x2563EB)))
                context.stroke(cup, with: .color(Color.white.opacity(0.55)), lineWidth: max(1.0, 14 * s))
            }
        }

        var head = Path()
        head.move(to: p(512, 902))
        head.addCurve(to: p(72, 620), control1: p(240, 902), control2: p(72, 792))
        head.addCurve(to: p(172, 128), control1: p(72, 414), control2: p(92, 178))
        head.addCurve(to: p(378, 220), control1: p(236, 98), control2: p(312, 160))
        head.addQuadCurve(to: p(646, 220), control: p(512, 180))
        head.addCurve(to: p(852, 128), control1: p(712, 160), control2: p(788, 98))
        head.addCurve(to: p(952, 620), control1: p(932, 178), control2: p(952, 414))
        head.addCurve(to: p(512, 902), control1: p(952, 792), control2: p(784, 902))
        head.closeSubpath()

        context.drawLayer { layer in
            layer.clip(to: head)

            layer.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(colors: [Color(hex: 0xFFB55A), Color(hex: 0xFF9332), Color(hex: 0xF2791D)]),
                    startPoint: p(512, 112),
                    endPoint: p(512, 820)
                )
            )

            drawInnerEars(in: &layer, scale: s, offsetX: ox, offsetY: oy - 16 * s)
            drawForeheadTufts(in: &layer, scale: s, offsetX: ox, offsetY: oy - 16 * s)

            var creamFur = Path()
            creamFur.move(to: p(-20, 730))
            creamFur.addCurve(to: p(340, 622), control1: p(80, 684), control2: p(210, 630))
            creamFur.addCurve(to: p(512, 588), control1: p(410, 616), control2: p(456, 588))
            creamFur.addCurve(to: p(684, 622), control1: p(568, 588), control2: p(614, 616))
            creamFur.addCurve(to: p(1044, 730), control1: p(814, 630), control2: p(944, 684))
            creamFur.addLine(to: p(1044, 960))
            creamFur.addLine(to: p(-20, 960))
            creamFur.closeSubpath()

            layer.fill(
                creamFur,
                with: .linearGradient(
                    Gradient(colors: [Color(hex: 0xFFFDF9), Color(hex: 0xFFF8F0), Color(hex: 0xEFE6DC)]),
                    startPoint: p(512, 595),
                    endPoint: p(512, 908)
                )
            )
        }

        context.stroke(
            head,
            with: .color(Color(hex: 0xCBD5E1).opacity(0.45)),
            lineWidth: max(0.8, 14 * s)
        )

        // Má hồng đậm hơn khi cổ vũ/khích lệ
        let blushOpacity: Double = (mood == .encouraging || mood == .cheering) ? 0.42 : 0.28
        let blushColor = Color(hex: 0xFF6B78).opacity(blushOpacity)
        context.fill(Path(ellipseIn: r(200, 588, 98, 46)), with: .color(blushColor))
        context.fill(Path(ellipseIn: r(726, 588, 98, 46)), with: .color(blushColor))

        // Râu mèo thanh mảnh
        let startLX: CGFloat = 154
        let startRX: CGFloat = 870
        let whiskerSpan: CGFloat = 90
        var whiskers = Path()
        whiskers.move(to: p(startLX, 582))
        whiskers.addQuadCurve(to: p(startLX - whiskerSpan, 558), control: p(startLX - whiskerSpan * 0.52, 562))
        whiskers.move(to: p(startLX - 4, 642))
        whiskers.addQuadCurve(to: p(startLX - whiskerSpan - 2, 654), control: p(startLX - whiskerSpan * 0.54, 640))
        whiskers.move(to: p(startRX, 582))
        whiskers.addQuadCurve(to: p(startRX + whiskerSpan, 558), control: p(startRX + whiskerSpan * 0.52, 562))
        whiskers.move(to: p(startRX + 4, 642))
        whiskers.addQuadCurve(to: p(startRX + whiskerSpan + 2, 654), control: p(startRX + whiskerSpan * 0.54, 640))
        context.stroke(
            whiskers,
            with: .color(Color(hex: 0xD96B1B).opacity(0.52)),
            style: StrokeStyle(lineWidth: max(0.8, 14 * s), lineCap: .round)
        )

        // Đôi mắt theo biểu cảm
        if mood == .cheering {
            for cx in [CGFloat(330), CGFloat(694)] {
                var happyEye = Path()
                happyEye.move(to: p(cx - 58, 534))
                happyEye.addQuadCurve(to: p(cx + 58, 534), control: p(cx, 444))
                context.stroke(
                    happyEye,
                    with: .color(Color(hex: 0x1D2036)),
                    style: StrokeStyle(lineWidth: max(1.6, 28 * s), lineCap: .round)
                )
            }
        } else {
            let eyeW: CGFloat = 132
            let eyeH: CGFloat = (mood == .proud || mood == .curious) ? 156 : 146
            let eyeCY: CGFloat = 522
            for cx in [CGFloat(328), CGFloat(696)] {
                let eyePath = Path(ellipseIn: r(cx - eyeW / 2, eyeCY - eyeH / 2, eyeW, eyeH))
                context.fill(eyePath, with: .color(Color(hex: 0x1D2036)))
                context.drawLayer { layer in
                    layer.clip(to: eyePath)
                    layer.fill(
                        Path(ellipseIn: r(cx - eyeW * 0.34, eyeCY + eyeH * 0.14, eyeW * 0.68, eyeH * 0.36)),
                        with: .color(Color(hex: 0x3B4478).opacity(0.55))
                    )
                    layer.fill(Path(ellipseIn: r(cx - 40, eyeCY - 52, 48, 52)), with: .color(.white))
                    layer.fill(Path(ellipseIn: r(cx + 14, eyeCY + 16, 20, 20)), with: .color(.white))
                }
            }
            if mood == .encouraging {
                // Lông mày dịu dàng động viên
                var brows = Path()
                brows.move(to: p(262, 422))
                brows.addQuadCurve(to: p(376, 404), control: p(320, 392))
                brows.move(to: p(762, 422))
                brows.addQuadCurve(to: p(648, 404), control: p(704, 392))
                context.stroke(brows, with: .color(Color(hex: 0xB45309).opacity(0.7)), style: StrokeStyle(lineWidth: max(1.1, 16 * s), lineCap: .round))
            }
        }

        // Mũi mèo nâu ấm bo tròn
        var nose = Path()
        nose.move(to: p(512, 624))
        nose.addCurve(to: p(558, 652), control1: p(546, 624), control2: p(562, 634))
        nose.addCurve(to: p(512, 686), control1: p(552, 672), control2: p(528, 686))
        nose.addCurve(to: p(466, 652), control1: p(496, 686), control2: p(472, 672))
        nose.addCurve(to: p(512, 624), control1: p(462, 634), control2: p(478, 624))
        nose.closeSubpath()
        context.fill(
            nose,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x8A4636), Color(hex: 0x662F22)]),
                startPoint: p(512, 624),
                endPoint: p(512, 686)
            )
        )
        context.fill(Path(ellipseIn: r(495, 633, 34, 11)), with: .color(Color.white.opacity(0.38)))

        // Miệng cười theo sắc thái
        if mood == .cheering || mood == .proud {
            var openMouth = Path()
            openMouth.move(to: p(444, 718))
            openMouth.addQuadCurve(to: p(580, 718), control: p(512, 732))
            openMouth.addCurve(to: p(512, 814), control1: p(576, 784), control2: p(546, 814))
            openMouth.addCurve(to: p(444, 718), control1: p(478, 814), control2: p(448, 784))
            openMouth.closeSubpath()
            context.fill(openMouth, with: .color(Color(hex: 0xFF6B8B)))
            context.stroke(openMouth, with: .color(Color(hex: 0x52281E)), style: StrokeStyle(lineWidth: max(1.0, 13 * s), lineJoin: .round))
        } else {
            var smile = Path()
            smile.move(to: p(512, 682))
            smile.addLine(to: p(512, 722))
            smile.move(to: p(424, 730))
            smile.addQuadCurve(to: p(512, 722), control: p(468, 774))
            smile.addQuadCurve(to: p(600, 730), control: p(556, 774))
            context.stroke(
                smile,
                with: .color(Color(hex: 0x52281E)),
                style: StrokeStyle(lineWidth: max(1.1, 16 * s), lineCap: .round, lineJoin: .round)
            )
        }

        // Bàn chân nhỏ nhắn giơ lên vẫy/chúc mừng hoặc đặt nhẹ phía dưới
        let leftPawRect: CGRect
        let rightPawRect: CGRect
        switch mood {
        case .cheering:
            leftPawRect = r(106, 714, 146, 118)
            rightPawRect = r(772, 714, 146, 118)
        case .curious:
            leftPawRect = r(272, 834, 140, 102)
            rightPawRect = r(756, 736, 142, 112)
        default:
            leftPawRect = r(288, 836, 140, 100)
            rightPawRect = r(596, 836, 140, 100)
        }
        for pawRect in [leftPawRect, rightPawRect] {
            let paw = Path(roundedRect: pawRect, cornerRadius: pawRect.height * 0.48)
            context.fill(paw, with: .color(Color(hex: 0xFFF9F2)))
            context.stroke(paw, with: .color(Color(hex: 0xD8C7B6)), lineWidth: max(0.8, 10 * s))
        }

        // Vương miện sao mini khi Tự hào (Proud)
        if mood == .proud {
            var crown = Path()
            crown.move(to: p(428, 178))
            crown.addLine(to: p(444, 88))
            crown.addLine(to: p(486, 134))
            crown.addLine(to: p(512, 68))
            crown.addLine(to: p(538, 134))
            crown.addLine(to: p(580, 88))
            crown.addLine(to: p(596, 178))
            crown.closeSubpath()
            context.fill(crown, with: .linearGradient(Gradient(colors: [Color(hex: 0xFDE047), Color(hex: 0xF59E0B)]), startPoint: p(512, 68), endPoint: p(512, 178)))
            context.stroke(crown, with: .color(Color(hex: 0xD97706)), style: StrokeStyle(lineWidth: max(0.9, 10 * s), lineJoin: .round))
        }

        if mood == .cheering || mood == .proud || mood == .happy {
            drawSparkle(in: &context, cx: 88, cy: 130, r: 44, scale: s, offsetX: ox, offsetY: oy, color: Color(hex: 0xFDE047))
            drawSparkle(in: &context, cx: 938, cy: 118, r: 36, scale: s, offsetX: ox, offsetY: oy, color: Color(hex: 0x38BDF8).opacity(0.9))
        } else if mood == .curious {
            drawSparkle(in: &context, cx: 920, cy: 132, r: 42, scale: s, offsetX: ox, offsetY: oy, color: Color(hex: 0xFBBF24))
        }
    }

    private static func drawInnerEars(in context: inout GraphicsContext, scale s: CGFloat, offsetX ox: CGFloat = 0, offsetY oy: CGFloat = 0) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { pt(x, y, scale: s, offsetX: ox, offsetY: oy) }

        var leftEar = Path()
        leftEar.move(to: p(204, 196))
        leftEar.addCurve(to: p(312, 274), control1: p(234, 186), control2: p(288, 228))
        leftEar.addCurve(to: p(170, 368), control1: p(322, 320), control2: p(224, 390))
        leftEar.addCurve(to: p(204, 196), control1: p(142, 344), control2: p(164, 216))
        leftEar.closeSubpath()

        var rightEar = Path()
        rightEar.move(to: p(820, 196))
        rightEar.addCurve(to: p(712, 274), control1: p(790, 186), control2: p(736, 228))
        rightEar.addCurve(to: p(854, 368), control1: p(702, 320), control2: p(800, 390))
        rightEar.addCurve(to: p(820, 196), control1: p(882, 344), control2: p(860, 216))
        rightEar.closeSubpath()

        let earFill = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [Color(hex: 0xFFE8D8), Color(hex: 0xFFC8AC)]),
            startPoint: p(512, 186),
            endPoint: p(512, 382)
        )
        context.fill(leftEar, with: earFill)
        context.fill(rightEar, with: earFill)
    }

    private static func drawForeheadTufts(in context: inout GraphicsContext, scale s: CGFloat, offsetX ox: CGFloat = 0, offsetY oy: CGFloat = 0) {
        drawSoftTuft(in: &context, cx: 454, cy: 256, w: 22, h: 66, angleDeg: -8, scale: s, offsetX: ox, offsetY: oy, color: Color(hex: 0xDE6B16).opacity(0.65))
        drawSoftTuft(in: &context, cx: 512, cy: 248, w: 24, h: 78, angleDeg: 0, scale: s, offsetX: ox, offsetY: oy, color: Color(hex: 0xDE6B16).opacity(0.72))
        drawSoftTuft(in: &context, cx: 570, cy: 256, w: 22, h: 66, angleDeg: 8, scale: s, offsetX: ox, offsetY: oy, color: Color(hex: 0xDE6B16).opacity(0.65))
    }

    private static func drawFacialFeatures(
        in context: inout GraphicsContext,
        scale s: CGFloat,
        offsetX ox: CGFloat = 0,
        offsetY oy: CGFloat = 0,
        whiskerSpan: CGFloat = 112
    ) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { pt(x, y, scale: s, offsetX: ox, offsetY: oy) }
        func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * s + ox, y: y * s + oy, width: w * s, height: h * s)
        }

        // Má hồng trên nền má cam
        let blushColor = Color(hex: 0xFF6B78).opacity(0.28)
        context.fill(Path(ellipseIn: r(204, 590, 96, 44)), with: .color(blushColor))
        context.fill(Path(ellipseIn: r(724, 590, 96, 44)), with: .color(blushColor))

        // Râu mèo cong thanh mảnh
        let startLX: CGFloat = 154
        let startRX: CGFloat = 870
        var whiskers = Path()
        whiskers.move(to: p(startLX, 584))
        whiskers.addQuadCurve(to: p(startLX - whiskerSpan, 560), control: p(startLX - whiskerSpan * 0.52, 564))
        whiskers.move(to: p(startLX - 4, 644))
        whiskers.addQuadCurve(to: p(startLX - whiskerSpan - 2, 656), control: p(startLX - whiskerSpan * 0.54, 642))
        whiskers.move(to: p(startRX, 584))
        whiskers.addQuadCurve(to: p(startRX + whiskerSpan, 560), control: p(startRX + whiskerSpan * 0.52, 564))
        whiskers.move(to: p(startRX + 4, 644))
        whiskers.addQuadCurve(to: p(startRX + whiskerSpan + 2, 656), control: p(startRX + whiskerSpan * 0.54, 642))
        context.stroke(
            whiskers,
            with: .color(Color(hex: 0xD96B1B).opacity(0.52)),
            style: StrokeStyle(lineWidth: max(0.8, 14 * s), lineCap: .round)
        )

        // Đôi mắt oval xanh tím sâu long lanh cân đối (không tròn trắng trừng mắt)
        let eyeW: CGFloat = 132
        let eyeH: CGFloat = 148
        let eyeCY: CGFloat = 524
        for cx in [CGFloat(328), CGFloat(696)] {
            let eyePath = Path(ellipseIn: r(cx - eyeW / 2, eyeCY - eyeH / 2, eyeW, eyeH))
            context.fill(eyePath, with: .color(Color(hex: 0x1D2036)))
            context.drawLayer { layer in
                layer.clip(to: eyePath)
                layer.fill(
                    Path(ellipseIn: r(cx - eyeW * 0.34, eyeCY + eyeH * 0.14, eyeW * 0.68, eyeH * 0.36)),
                    with: .color(Color(hex: 0x3B4478).opacity(0.55))
                )
                layer.fill(Path(ellipseIn: r(cx - 40, eyeCY - 50, 46, 50)), with: .color(.white))
                layer.fill(Path(ellipseIn: r(cx + 16, eyeCY + 16, 18, 18)), with: .color(.white))
            }
        }

        // Mũi mèo nâu ấm bo tròn
        var nose = Path()
        nose.move(to: p(512, 626))
        nose.addCurve(to: p(558, 654), control1: p(546, 626), control2: p(562, 636))
        nose.addCurve(to: p(512, 688), control1: p(552, 674), control2: p(528, 688))
        nose.addCurve(to: p(466, 654), control1: p(496, 688), control2: p(472, 674))
        nose.addCurve(to: p(512, 626), control1: p(462, 636), control2: p(478, 626))
        nose.closeSubpath()
        context.fill(
            nose,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x8A4636), Color(hex: 0x662F22)]),
                startPoint: p(512, 626),
                endPoint: p(512, 688)
            )
        )
        context.fill(Path(ellipseIn: r(495, 635, 34, 11)), with: .color(Color.white.opacity(0.38)))

        // Nụ cười :3 khép nhẹ hiền hòa
        var smile = Path()
        smile.move(to: p(512, 684))
        smile.addLine(to: p(512, 726))
        smile.move(to: p(424, 734))
        smile.addQuadCurve(to: p(512, 726), control: p(468, 778))
        smile.addQuadCurve(to: p(600, 734), control: p(556, 778))
        context.stroke(
            smile,
            with: .color(Color(hex: 0x52281E)),
            style: StrokeStyle(lineWidth: max(1.1, 16 * s), lineCap: .round, lineJoin: .round)
        )
    }

    private static func drawSparkle(
        in context: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        r radius: CGFloat,
        scale s: CGFloat,
        offsetX ox: CGFloat,
        offsetY oy: CGFloat,
        color: Color
    ) {
        let sx = cx * s + ox
        let sy = cy * s + oy
        let sr = radius * s
        var spark = Path()
        spark.move(to: CGPoint(x: sx, y: sy - sr))
        spark.addQuadCurve(to: CGPoint(x: sx + sr, y: sy), control: CGPoint(x: sx + sr * 0.18, y: sy - sr * 0.18))
        spark.addQuadCurve(to: CGPoint(x: sx, y: sy + sr), control: CGPoint(x: sx + sr * 0.18, y: sy + sr * 0.18))
        spark.addQuadCurve(to: CGPoint(x: sx - sr, y: sy), control: CGPoint(x: sx - sr * 0.18, y: sy + sr * 0.18))
        spark.addQuadCurve(to: CGPoint(x: sx, y: sy - sr), control: CGPoint(x: sx - sr * 0.18, y: sy - sr * 0.18))
        spark.closeSubpath()
        context.fill(spark, with: .color(color))
    }
}

public struct PeekingMascotView: View {
    public let size: CGFloat
    public let withCloud: Bool
    public init(size: CGFloat = 40, withCloud: Bool = false) {
        self.size = size
        self.withCloud = withCloud
    }
    public var body: some View {
        ScrollingoMascotView(width: size)
    }
}

