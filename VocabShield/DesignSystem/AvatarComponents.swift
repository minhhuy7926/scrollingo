import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - V42.0 User Avatar View & Circular Avatar Editor (EduPetal Architecture)

/// Hiển thị ảnh đại diện người dùng theo từng tài khoản (`ownerId`):
/// - Nếu tài khoản đã lưu ảnh đại diện (từ Thư viện ảnh hoặc Preset đã cắt chỉnh), hiển thị ảnh tròn sắc nét.
/// - Nếu chưa có ảnh riêng: chế độ Khách hiển thị Mèo Cam Scrollingo; tài khoản đăng nhập hiển thị chữ cái đầu trên nền Gradient Cobalt.
public struct ScrollingoAvatarView: View {
    public let ownerId: String
    public let avatarPath: String?
    public let displayName: String
    public let isGuest: Bool
    public let size: CGFloat
    public let showBorder: Bool
    public let borderColor: Color

    #if canImport(UIKit)
    @State private var loadedImage: UIImage?
    #endif

    public init(
        ownerId: String,
        avatarPath: String?,
        displayName: String,
        isGuest: Bool = false,
        size: CGFloat = 60,
        showBorder: Bool = true,
        borderColor: Color = Theme.Colors.prepBlue.opacity(0.35)
    ) {
        self.ownerId = ownerId
        self.avatarPath = avatarPath
        self.displayName = displayName
        self.isGuest = isGuest
        self.size = size
        self.showBorder = showBorder
        self.borderColor = borderColor
    }

    public var body: some View {
        ZStack {
            #if canImport(UIKit)
            if let image = loadedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                fallbackAvatarContent
            }
            #else
            fallbackAvatarContent
            #endif
        }
        .frame(width: size, height: size)
        .overlay(
            Circle()
                .stroke(showBorder ? borderColor : Color.clear, lineWidth: max(1.5, size / 30.0))
        )
        #if canImport(UIKit)
        .onAppear {
            reloadAvatarImage()
        }
        .onChange(of: avatarPath) { _, _ in
            reloadAvatarImage()
        }
        .onChange(of: ownerId) { _, _ in
            reloadAvatarImage()
        }
        #endif
    }

    @ViewBuilder
    private var fallbackAvatarContent: some View {
        if isGuest {
            ZStack {
                Circle()
                    .fill(Theme.Colors.streakOrangeTint)
                    .frame(width: size, height: size)
                ScrollingoMascotView(width: size * 0.76)
            }
        } else {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x2563EB), Color(hex: 0x0EA5E9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)

                Text(Self.initials(from: displayName))
                    .font(AppTypography.custom(.montserratSemiBold, size: max(12, size * 0.35), relativeTo: .headline))
                    .foregroundStyle(.white)
            }
        }
    }

    public static func initials(from name: String) -> String {
        let words = name.split(separator: " ").filter { !$0.isEmpty }
        if words.count >= 2 {
            let first = words.first?.prefix(1) ?? ""
            let last = words.last?.prefix(1) ?? ""
            return "\(first)\(last)".uppercased()
        }
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "S" : String(cleaned.prefix(2)).uppercased()
    }

    #if canImport(UIKit)
    private func reloadAvatarImage() {
        guard let path = avatarPath, !path.isEmpty else {
            loadedImage = nil
            return
        }
        loadedImage = AvatarStorageService.shared.loadAvatar(named: path, ownerId: ownerId)
    }
    #endif
}

#if canImport(UIKit)
public struct AvatarEditItem: Identifiable {
    public let id = UUID()
    public let image: UIImage
    public init(image: UIImage) {
        self.image = image
    }
}

/// Trình chỉnh sửa ảnh đại diện khung tròn (kéo di chuyển, chụm/kéo thanh trượt phóng to, xoay 90°, chọn nhanh preset Mèo Cam — tham khảo EduPetal)
public struct AvatarEditorView: View {
    private let outputSize: CGFloat = 512

    @State private var baseImage: UIImage
    @State private var zoom: CGFloat = 1
    @State private var lastZoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var cropDiameter: CGFloat = 260

    private let onCancel: () -> Void
    private let onDone: (UIImage) -> Void

    public init(
        image: UIImage,
        onCancel: @escaping () -> Void,
        onDone: @escaping (UIImage) -> Void
    ) {
        _baseImage = State(initialValue: Self.normalized(image))
        self.onCancel = onCancel
        self.onDone = onDone
    }

    public var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let diameter: CGFloat = min(geo.size.width - 48, 280)
                editorContent(width: geo.size.width, diameter: diameter)
                    .background(Theme.Colors.background.ignoresSafeArea())
                    .onAppear { cropDiameter = diameter }
                    .onChange(of: geo.size) { _, _ in cropDiameter = diameter }
            }
            .navigationTitle("Chỉnh ảnh đại diện")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        finish()
                    }
                    .bold()
                    .foregroundStyle(Theme.Colors.prepBlue)
                }
            }
        }
    }

    private func editorContent(width: CGFloat, diameter: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ZStack {
                    Color(hex: 0x0F172A)
                    cropCanvas(diameter: diameter)
                        .frame(width: width, height: diameter + 28)
                }
                .frame(height: diameter + 28)
                .clipped()

                VStack(spacing: 14) {
                    Text("Kéo để di chuyển • Chụm 2 ngón hoặc kéo thanh trượt để phóng to")
                        .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .multilineTextAlignment(.center)

                    zoomSliderRow(diameter: diameter)
                    rotateAndResetRow
                    presetPickerSection
                    actionButtonsRow
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }

    private func zoomSliderRow(diameter: CGFloat) -> some View {
        HStack(spacing: 12) {
            ScrollingoInlineIcon("minus.magnifyingglass", size: 18, color: Theme.Colors.adaptiveSecondaryText)
            Slider(value: zoomBinding(diameter: diameter), in: 1...4)
                .tint(Theme.Colors.prepBlue)
            ScrollingoInlineIcon("plus.magnifyingglass", size: 18, color: Theme.Colors.adaptiveSecondaryText)
        }
    }

    private var rotateAndResetRow: some View {
        HStack(spacing: 12) {
            toolButton("Xoay 90°", icon: "rotate.right") {
                rotate()
            }
            .accessibilityIdentifier("avatar_editor_rotate_button")

            toolButton("Đặt lại", icon: "arrow.counterclockwise") {
                reset()
            }
            .accessibilityIdentifier("avatar_editor_reset_button")
        }
    }

    private var presetPickerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hoặc chọn nhanh Avatar Scrollingo")
                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(ScrollingoAvatarPreset.allCases) { preset in
                        presetItemButton(for: preset)
                    }
                }
            }
        }
        .padding(.top, 2)
    }

    private func presetItemButton(for preset: ScrollingoAvatarPreset) -> some View {
        Button {
            baseImage = Self.normalized(AvatarStorageService.renderPresetAvatarImage(preset, size: 512))
            reset()
        } label: {
            VStack(spacing: 4) {
                Image(uiImage: AvatarStorageService.renderPresetAvatarImage(preset, size: 96))
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
                    )
                Text(preset.title)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .lineLimit(1)
            }
            .frame(width: 72)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("avatar_preset_\(preset.rawValue)")
    }

    private var actionButtonsRow: some View {
        HStack(spacing: 12) {
            Button(action: onCancel) {
                Text("Hủy")
                    .font(AppTypography.secondaryButton)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.surface,
                    depthColor: Theme.Colors.tactileBorderBottom,
                    borderColor: Theme.Colors.cardBorder,
                    cornerRadius: 14,
                    depthHeight: 3
                )
            )
            .accessibilityIdentifier("avatar_editor_cancel_button")

            Button {
                finish()
            } label: {
                HStack(spacing: 6) {
                    ScrollingoInlineIcon("checkmark.circle.fill", size: 18, color: .white, accentColor: Color(hex: 0xFFC800))
                    Text("Lưu ảnh đại diện")
                }
                .font(AppTypography.secondaryButton)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.learningGreen,
                    depthColor: Theme.Colors.learningGreenDepth,
                    cornerRadius: 14,
                    depthHeight: 3.5
                )
            )
            .accessibilityIdentifier("avatar_editor_save_button")
        }
        .padding(.top, 4)
    }

    private func toolButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                ScrollingoInlineIcon(icon, size: 15, color: Theme.Colors.prepBlue)
                Text(title)
            }
            .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
    }

    private func cropCanvas(diameter: CGFloat) -> some View {
        let scale = displayScale(diameter: diameter)
        let size = baseImage.size

        return ZStack {
            Image(uiImage: baseImage)
                .resizable()
                .frame(width: size.width * scale, height: size.height * scale)
                .offset(offset)

            Rectangle()
                .fill(Color.black.opacity(0.60))
                .mask(
                    ZStack {
                        Rectangle()
                        Circle()
                            .frame(width: diameter, height: diameter)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                )
                .allowsHitTesting(false)

            Circle()
                .stroke(Color.white.opacity(0.92), lineWidth: 2)
                .frame(width: diameter, height: diameter)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { value in
                    offset = clamped(
                        CGSize(
                            width: lastOffset.width + value.translation.width,
                            height: lastOffset.height + value.translation.height
                        ),
                        diameter: diameter
                    )
                }
                .onEnded { _ in lastOffset = offset }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    zoom = min(max(lastZoom * value.magnification, 1), 4)
                    offset = clamped(offset, diameter: diameter)
                }
                .onEnded { _ in
                    lastZoom = zoom
                    lastOffset = offset
                }
        )
    }

    private func zoomBinding(diameter: CGFloat) -> Binding<CGFloat> {
        Binding(
            get: { zoom },
            set: { newValue in
                zoom = newValue
                lastZoom = newValue
                offset = clamped(offset, diameter: diameter)
                lastOffset = offset
            }
        )
    }

    private func displayScale(diameter: CGFloat) -> CGFloat {
        let minSide = max(min(baseImage.size.width, baseImage.size.height), 1)
        return diameter / minSide * zoom
    }

    private func clamped(_ value: CGSize, diameter: CGFloat) -> CGSize {
        let scale = displayScale(diameter: diameter)
        let maxX = max((baseImage.size.width * scale - diameter) / 2, 0)
        let maxY = max((baseImage.size.height * scale - diameter) / 2, 0)
        return CGSize(
            width: min(max(value.width, -maxX), maxX),
            height: min(max(value.height, -maxY), maxY)
        )
    }

    private func reset() {
        withAnimation(.easeOut(duration: 0.2)) {
            zoom = 1
            lastZoom = 1
            offset = .zero
            lastOffset = .zero
        }
    }

    private func rotate() {
        baseImage = Self.rotated90(baseImage)
        offset = .zero
        lastOffset = .zero
    }

    private func finish() {
        let diameter = max(1, cropDiameter)
        let scale = displayScale(diameter: diameter)
        let ratio = outputSize / diameter
        let drawW = baseImage.size.width * scale * ratio
        let drawH = baseImage.size.height * scale * ratio
        let originX = outputSize / 2 - drawW / 2 + offset.width * ratio
        let originY = outputSize / 2 - drawH / 2 + offset.height * ratio

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: outputSize, height: outputSize), format: format)
        let result = renderer.image { _ in
            baseImage.draw(in: CGRect(x: originX, y: originY, width: drawW, height: drawH))
        }
        onDone(result)
    }

    private static func normalized(_ image: UIImage) -> UIImage {
        let maxSide: CGFloat = 1200
        let longest = max(image.size.width, image.size.height, 1)
        let ratio = longest > maxSide ? maxSide / longest : 1
        let newSize = CGSize(width: max(1, image.size.width * ratio), height: max(1, image.size.height * ratio))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    private static func rotated90(_ image: UIImage) -> UIImage {
        let newSize = CGSize(width: image.size.height, height: image.size.width)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { ctx in
            ctx.cgContext.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            ctx.cgContext.rotate(by: .pi / 2)
            image.draw(in: CGRect(
                x: -image.size.width / 2,
                y: -image.size.height / 2,
                width: image.size.width,
                height: image.size.height
            ))
        }
    }
}
#endif

