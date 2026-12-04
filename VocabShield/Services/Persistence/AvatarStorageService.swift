import Foundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - V42.0 Per-Account Avatar Storage Service (EduPetal Architecture)

public enum ScrollingoAvatarPreset: String, CaseIterable, Identifiable, Sendable {
    case catCobalt = "cat_cobalt"
    case catSunrise = "cat_sunrise"
    case scholarGreen = "scholar_green"
    case crownRoyal = "crown_royal"
    case shieldGold = "shield_gold"
    case starExplorer = "star_explorer"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .catCobalt: return "Mèo Cobalt"
        case .catSunrise: return "Mèo Bình Minh"
        case .scholarGreen: return "Học Giả Xanh"
        case .crownRoyal: return "Vương Miện"
        case .shieldGold: return "Lá Chắn Vàng"
        case .starExplorer: return "Sao Khám Phá"
        }
    }

    public var topHex: UInt32 {
        switch self {
        case .catCobalt: return 0x2563EB
        case .catSunrise: return 0xFF9600
        case .scholarGreen: return 0x58CC02
        case .crownRoyal: return 0x8B5CF6
        case .shieldGold: return 0xF59E0B
        case .starExplorer: return 0x0EA5E9
        }
    }

    public var bottomHex: UInt32 {
        switch self {
        case .catCobalt: return 0x164EC9
        case .catSunrise: return 0xEA580C
        case .scholarGreen: return 0x16A34A
        case .crownRoyal: return 0x6D28D9
        case .shieldGold: return 0xD97706
        case .starExplorer: return 0x0284C7
        }
    }

    public var symbolName: String {
        switch self {
        case .catCobalt, .catSunrise: return "cat.fill"
        case .scholarGreen: return "graduationcap.fill"
        case .crownRoyal: return "crown.fill"
        case .shieldGold: return "checkmark.shield.fill"
        case .starExplorer: return "sparkles"
        }
    }
}

public enum AvatarStorageError: Error, LocalizedError {
    case compressionFailed
    case fileWriteFailed
    case unauthorizedOwner

    public var errorDescription: String? {
        switch self {
        case .compressionFailed:
            return "Không thể nén dữ liệu ảnh đại diện."
        case .fileWriteFailed:
            return "Không thể lưu tệp ảnh đại diện vào bộ nhớ."
        case .unauthorizedOwner:
            return "Đường dẫn ảnh đại diện không thuộc tài khoản hiện tại."
        }
    }
}

/// Dịch vụ lưu trữ, cắt vuông 512x512, nén JPEG và quản lý vòng đời ảnh đại diện (Avatar) cô lập theo từng tài khoản (`ownerId`).
/// Tuân thủ kiến trúc On-Device Per-User Storage từ EduPetal: lưu tệp trên đĩa theo `"<sanitizedOwnerId>/<fileName>"`, không lưu binary vào SwiftData.
public final class AvatarStorageService: @unchecked Sendable {
    public static let shared = AvatarStorageService()
    public static let avatarPathKeyPrefix = "Scrollingo_User_AvatarPath_"

    private let fileManager = FileManager.default
    private let cache = NSCache<NSString, AnyObject>()
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func clearMemoryCache() {
        cache.removeAllObjects()
    }

    public static func sanitizeOwnerId(_ rawOwnerId: String?) -> String {
        let fallback = "guest_local"
        guard let raw = rawOwnerId?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return fallback
        }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-."))
        let cleaned = String(raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        return cleaned.isEmpty ? fallback : cleaned
    }

    public func avatarsDirectoryURL(for ownerId: String) -> URL {
        let sanitized = Self.sanitizeOwnerId(ownerId)
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let dir = appSupport
            .appendingPathComponent("ScrollingoUsers", isDirectory: true)
            .appendingPathComponent(sanitized, isDirectory: true)
            .appendingPathComponent("Media/Avatars", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private func storageKey(for ownerId: String) -> String {
        "\(Self.avatarPathKeyPrefix)\(Self.sanitizeOwnerId(ownerId))"
    }

    public func avatarPath(for ownerId: String) -> String? {
        defaults.string(forKey: storageKey(for: ownerId))
    }

    public func setAvatarPath(_ path: String?, for ownerId: String) {
        let key = storageKey(for: ownerId)
        if let path, !path.isEmpty {
            defaults.set(path, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    public func verifyAndExtractFileName(from relativePath: String, expectedOwnerId: String) throws -> (ownerId: String, fileName: String) {
        let sanitizedExpected = Self.sanitizeOwnerId(expectedOwnerId)
        let parts = relativePath.split(separator: "/").map(String.init)
        guard parts.count == 2,
              parts[0] == sanitizedExpected,
              !parts[1].isEmpty,
              !parts[1].contains("..") else {
            throw AvatarStorageError.unauthorizedOwner
        }
        return (parts[0], parts[1])
    }

    @discardableResult
    public func saveAvatarData(
        _ data: Data,
        prefix: String = "user",
        ownerId: String,
        oldAvatarPath: String? = nil
    ) throws -> String {
        let sanitizedOwner = Self.sanitizeOwnerId(ownerId)
        let rawFileName = "avatar_\(prefix)_\(UUID().uuidString.prefix(8)).jpg"
        let fileURL = avatarsDirectoryURL(for: sanitizedOwner).appendingPathComponent(rawFileName)

        do {
            try data.write(to: fileURL, options: .atomic)
        } catch {
            throw AvatarStorageError.fileWriteFailed
        }

        let scopedPath = "\(sanitizedOwner)/\(rawFileName)"
        if let old = oldAvatarPath, !old.isEmpty, old != scopedPath {
            deleteAvatar(named: old, ownerId: sanitizedOwner)
        }
        setAvatarPath(scopedPath, for: sanitizedOwner)
        return scopedPath
    }

    #if canImport(UIKit)
    @discardableResult
    public func saveAvatar(
        image: UIImage,
        prefix: String = "user",
        ownerId: String,
        oldAvatarPath: String? = nil
    ) throws -> String {
        let processed = cropToSquareAndResize(image: image, targetSize: CGSize(width: 512, height: 512))
        guard let data = processed.jpegData(compressionQuality: 0.84) else {
            throw AvatarStorageError.compressionFailed
        }
        let scopedPath = try saveAvatarData(data, prefix: prefix, ownerId: ownerId, oldAvatarPath: oldAvatarPath)
        cache.setObject(processed, forKey: scopedPath as NSString)
        return scopedPath
    }

    @discardableResult
    public func savePresetAvatar(
        _ preset: ScrollingoAvatarPreset,
        ownerId: String,
        oldAvatarPath: String? = nil
    ) throws -> String {
        let rendered = Self.renderPresetAvatarImage(preset, size: 512)
        return try saveAvatar(image: rendered, prefix: preset.rawValue, ownerId: ownerId, oldAvatarPath: oldAvatarPath)
    }

    public func loadAvatar(named relativePath: String, ownerId: String) -> UIImage? {
        guard let (verifiedOwner, fileName) = try? verifyAndExtractFileName(from: relativePath, expectedOwnerId: ownerId) else {
            return nil
        }
        let cacheKey = "\(verifiedOwner)/\(fileName)" as NSString
        if let cached = cache.object(forKey: cacheKey) as? UIImage {
            return cached
        }
        let fileURL = avatarsDirectoryURL(for: verifiedOwner).appendingPathComponent(fileName)
        guard fileManager.fileExists(atPath: fileURL.path),
              let image = UIImage(contentsOfFile: fileURL.path) else {
            return nil
        }
        cache.setObject(image, forKey: cacheKey)
        return image
    }

    private static let presetRenderCache = NSCache<NSString, UIImage>()

    public static func renderPresetAvatarImage(_ preset: ScrollingoAvatarPreset, size: CGFloat = 512) -> UIImage {
        let cacheKey = "\(preset.rawValue)_\(Int((size * 10).rounded()))" as NSString
        if let cached = presetRenderCache.object(forKey: cacheKey) {
            return cached
        }

        let rendered: UIImage
        if preset == .catCobalt {
            rendered = ScrollingoBrandIconRenderer.makeOrangeCatLogoImage(
                size: CGSize(width: size, height: size),
                cornerRadius: 0
            )
        } else {
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)

            rendered = renderer.image { ctx in
                let cg = ctx.cgContext
                let rect = CGRect(x: 0, y: 0, width: size, height: size)
                let colorSpace = CGColorSpaceCreateDeviceRGB()

                func uiColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> UIColor {
                    UIColor(
                        red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                        blue: CGFloat(hex & 0xFF) / 255.0,
                        alpha: alpha
                    )
                }

                if let grad = CGGradient(
                    colorsSpace: colorSpace,
                    colors: [uiColor(preset.topHex).cgColor, uiColor(preset.bottomHex).cgColor] as CFArray,
                    locations: [0.0, 1.0]
                ) {
                    cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size, y: size), options: [])
                }

                // Vòng sáng trang trí
                uiColor(0xFFFFFF, alpha: 0.16).setFill()
                UIBezierPath(ovalIn: rect.insetBy(dx: size * 0.12, dy: size * 0.12)).fill()

                if preset == .catSunrise {
                    let catImg = ScrollingoBrandIconRenderer.makeOrangeCatLogoImage(
                        size: CGSize(width: size * 0.78, height: size * 0.78),
                        cornerRadius: size * 0.39
                    )
                    catImg.draw(in: CGRect(x: size * 0.11, y: size * 0.11, width: size * 0.78, height: size * 0.78))
                } else {
                    Self.drawChunkyPresetEmblem(in: cg, preset: preset, size: size)
                }
            }
        }
        presetRenderCache.setObject(rendered, forKey: cacheKey)
        return rendered
    }

    private nonisolated static func drawChunkyPresetEmblem(in cg: CGContext, preset: ScrollingoAvatarPreset, size: CGFloat) {
        let s = size / 100.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        func rc(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
        }
        func color(_ hex: UInt32, alpha: CGFloat = 1.0) -> UIColor {
            UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: alpha
            )
        }

        // Khối đĩa 2.5D trung tâm: gờ đáy nổi 3D + mặt sáng + vệt bóng trắng góc trên trái
        let discRect = rc(17, 17, 66, 66)
        let depthRect = rc(17, 21.5, 66, 66)
        color(preset.bottomHex, alpha: 0.92).setFill()
        UIBezierPath(roundedRect: depthRect, cornerRadius: 22 * s).fill()

        color(0xFFFFFF, alpha: 0.22).setFill()
        UIBezierPath(roundedRect: discRect, cornerRadius: 22 * s).fill()

        color(0xFFFFFF, alpha: 0.26).setStroke()
        let border = UIBezierPath(roundedRect: discRect.insetBy(dx: 1.2 * s, dy: 1.2 * s), cornerRadius: 21 * s)
        border.lineWidth = max(1.2, 2.2 * s)
        border.stroke()

        cg.saveGState()
        cg.translateBy(x: 31 * s, y: 24 * s)
        cg.rotate(by: -0.36)
        color(0xFFFFFF, alpha: 0.34).setFill()
        UIBezierPath(roundedRect: CGRect(x: -11 * s, y: -2.4 * s, width: 22 * s, height: 4.8 * s), cornerRadius: 2.4 * s).fill()
        cg.restoreGState()

        let creamWhite = color(0xFFFDF7)
        let warmGold = color(0xFFC800)
        let deepGold = color(0xD97706)
        let leafGreen = color(0x58CC02)

        switch preset {
        case .scholarGreen:
            // Mũ tốt nghiệp 2.5D bo tròn mập + tua rua vàng
            color(0xE2E8F0).setFill()
            UIBezierPath(roundedRect: rc(34, 52, 32, 19), cornerRadius: 7 * s).fill()

            let cap = UIBezierPath()
            cap.move(to: pt(50, 24))
            cap.addLine(to: pt(80, 41))
            cap.addLine(to: pt(50, 58))
            cap.addLine(to: pt(20, 41))
            cap.close()
            creamWhite.setFill()
            cap.fill()

            let cord = UIBezierPath()
            cord.move(to: pt(72, 44))
            cord.addLine(to: pt(72, 65))
            cord.lineWidth = max(2, 4.5 * s)
            cord.lineCapStyle = .round
            warmGold.setStroke()
            cord.stroke()
            warmGold.setFill()
            UIBezierPath(ovalIn: rc(67.5, 62, 9, 9)).fill()

        case .crownRoyal:
            // Vương miện 3 đỉnh bo tròn phồng + đế cam vàng
            deepGold.setFill()
            UIBezierPath(roundedRect: rc(24, 65, 52, 11), cornerRadius: 5.5 * s).fill()

            let crown = UIBezierPath()
            crown.move(to: pt(24, 65))
            crown.addLine(to: pt(20, 34))
            crown.addLine(to: pt(38, 49))
            crown.addLine(to: pt(50, 25))
            crown.addLine(to: pt(62, 49))
            crown.addLine(to: pt(80, 34))
            crown.addLine(to: pt(76, 65))
            crown.close()
            crown.lineJoinStyle = .round
            warmGold.setFill()
            crown.fill()

            creamWhite.setFill()
            UIBezierPath(ovalIn: rc(45.5, 45, 9, 9)).fill()
            UIBezierPath(ovalIn: rc(17, 29, 8, 8)).fill()
            UIBezierPath(ovalIn: rc(46, 20, 8, 8)).fill()
            UIBezierPath(ovalIn: rc(75, 29, 8, 8)).fill()

        case .shieldGold:
            // Khiên bảo vệ 2.5D bo tròn + dấu tích xanh lá
            let shield = UIBezierPath()
            shield.move(to: pt(50, 21))
            shield.addQuadCurve(to: pt(76, 30), controlPoint: pt(65, 22))
            shield.addCurve(to: pt(50, 80), controlPoint1: pt(76, 56), controlPoint2: pt(65, 72))
            shield.addCurve(to: pt(24, 30), controlPoint1: pt(35, 72), controlPoint2: pt(24, 56))
            shield.addQuadCurve(to: pt(50, 21), controlPoint: pt(35, 22))
            shield.close()
            creamWhite.setFill()
            shield.fill()

            let check = UIBezierPath()
            check.move(to: pt(36, 51))
            check.addLine(to: pt(46, 61))
            check.addLine(to: pt(64, 41))
            check.lineWidth = max(3, 8 * s)
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            leafGreen.setStroke()
            check.stroke()

        case .starExplorer:
            // Sao lấp lánh 4 cánh mập + 2 sao phụ
            func addFourPointStar(cx: CGFloat, cy: CGFloat, outer: CGFloat, inner: CGFloat) -> UIBezierPath {
                let p = UIBezierPath()
                for idx in 0..<8 {
                    let angle = (Double(idx) * 45.0 - 90.0) * .pi / 180.0
                    let r = (idx % 2 == 0) ? outer : inner
                    let point = pt(cx + CGFloat(cos(angle)) * r, cy + CGFloat(sin(angle)) * r)
                    if idx == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
                p.close()
                return p
            }

            warmGold.setFill()
            addFourPointStar(cx: 47, cy: 52, outer: 24, inner: 10).fill()
            creamWhite.setFill()
            addFourPointStar(cx: 72, cy: 31, outer: 10, inner: 4.2).fill()
            UIBezierPath(ovalIn: rc(24, 67, 8, 8)).fill()

        case .catCobalt, .catSunrise:
            break
        }
    }

    private func cropToSquareAndResize(image: UIImage, targetSize: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        // Normalize orientation first
        let normalized = UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        let side = max(1, min(normalized.size.width, normalized.size.height))
        let originX = (normalized.size.width - side) / 2.0
        let originY = (normalized.size.height - side) / 2.0
        let cropRect = CGRect(x: originX, y: originY, width: side, height: side)

        let cropped: UIImage
        if let cgImage = normalized.cgImage?.cropping(to: cropRect) {
            cropped = UIImage(cgImage: cgImage, scale: 1.0, orientation: .up)
        } else {
            cropped = normalized
        }

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            cropped.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
    #endif

    public func deleteAvatar(named relativePath: String, ownerId: String) {
        guard let (verifiedOwner, fileName) = try? verifyAndExtractFileName(from: relativePath, expectedOwnerId: ownerId) else {
            return
        }
        let cacheKey = "\(verifiedOwner)/\(fileName)" as NSString
        cache.removeObject(forKey: cacheKey)
        let fileURL = avatarsDirectoryURL(for: verifiedOwner).appendingPathComponent(fileName)
        if fileManager.fileExists(atPath: fileURL.path) {
            try? fileManager.removeItem(at: fileURL)
        }
        if avatarPath(for: verifiedOwner) == relativePath {
            setAvatarPath(nil, for: verifiedOwner)
        }
    }

    public func deleteAllAvatars(for ownerId: String) {
        let sanitized = Self.sanitizeOwnerId(ownerId)
        setAvatarPath(nil, for: sanitized)
        cache.removeAllObjects()
        if let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            let ownerDir = appSupport
                .appendingPathComponent("ScrollingoUsers", isDirectory: true)
                .appendingPathComponent(sanitized, isDirectory: true)
            if fileManager.fileExists(atPath: ownerDir.path) {
                try? fileManager.removeItem(at: ownerDir)
            }
        }
    }

    public func avatarFileExists(named relativePath: String, ownerId: String) -> Bool {
        guard let (verifiedOwner, fileName) = try? verifyAndExtractFileName(from: relativePath, expectedOwnerId: ownerId) else {
            return false
        }
        let fileURL = avatarsDirectoryURL(for: verifiedOwner).appendingPathComponent(fileName)
        return fileManager.fileExists(atPath: fileURL.path)
    }
}
