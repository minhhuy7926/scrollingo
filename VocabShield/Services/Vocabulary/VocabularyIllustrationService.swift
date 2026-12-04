import Foundation
import ImageIO
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Phân loại nhóm từ hỗ trợ minh họa trực quan thích ứng (V21.0 §7)
public enum VocabularyVisualKind: String, Codable, Sendable {
    case concreteObject     = "concreteObject"
    case action             = "action"
    case feelingOrAttribute = "feelingOrAttribute"
    case abstractConcept    = "abstractConcept"
}

/// Nguồn gốc của hình minh họa theo thứ tự ưu tiên (§4.1)
public enum IllustrationSourceType: String, Codable, Sendable {
    case curatedBuiltIn     = "curatedBuiltIn"
    case userCustomPhoto    = "userCustomPhoto"
    case contextualFallback = "contextualFallback"
}

/// Mô tả siêu dữ liệu minh họa gắn chặt với một nghĩa cụ thể (`WordSense`)
public struct WordIllustrationDescriptor: Equatable, Sendable {
    public let senseKey: String
    public let word: String
    public let partOfSpeech: String
    public let vietnameseMeaning: String
    public let visualKind: VocabularyVisualKind
    public let sourceType: IllustrationSourceType
    public let primarySymbol: String
    public let secondarySymbol: String?
    public let pastelBackgroundHex: UInt32
    public let accentHex: UInt32
    public let badgeEmoji: String
    public let captionLabel: String
    public let isIllustratable: Bool

    public init(
        senseKey: String,
        word: String,
        partOfSpeech: String,
        vietnameseMeaning: String,
        visualKind: VocabularyVisualKind,
        sourceType: IllustrationSourceType = .curatedBuiltIn,
        primarySymbol: String,
        secondarySymbol: String? = nil,
        pastelBackgroundHex: UInt32,
        accentHex: UInt32,
        badgeEmoji: String,
        captionLabel: String = "",
        isIllustratable: Bool = true
    ) {
        self.senseKey = senseKey
        self.word = word
        self.partOfSpeech = partOfSpeech
        self.vietnameseMeaning = vietnameseMeaning
        self.visualKind = visualKind
        self.sourceType = sourceType
        self.primarySymbol = primarySymbol
        self.secondarySymbol = secondarySymbol
        self.pastelBackgroundHex = pastelBackgroundHex
        self.accentHex = accentHex
        self.badgeEmoji = badgeEmoji
        self.captionLabel = captionLabel
        self.isIllustratable = isIllustratable
    }
}

/// Bộ nhớ đệm 2 tầng (RAM `NSCache` + Disk `Caches/ScrollingoIllustrations`) cho hình minh họa theo `WordSense` (V26.2 §4.2):
/// - Tự động giới hạn dung lượng RAM (28 MB) và ổ đĩa (120 MB) theo chiến lược LRU/cũ nhất.
/// - Không bao giờ xóa ảnh tùy chỉnh do người dùng upload (`ScrollingoCustomIllustrations`).
public final class VocabularyIllustrationCache: @unchecked Sendable {
    public static let cacheVersion = "v39.0"
    public static let defaultMemoryLimitBytes: Int = 28 * 1024 * 1024
    public static let defaultDiskLimitBytes: Int64 = 120 * 1024 * 1024

    #if canImport(UIKit)
    private let memoryCache = NSCache<NSString, UIImage>()
    #endif
    private let fileManager = FileManager.default
    private let lock = NSLock()
    public let maxDiskCacheBytes: Int64

    public let diskCacheDirectory: URL
    public let customImagesDirectory: URL

    public init(
        memoryLimitBytes: Int = defaultMemoryLimitBytes,
        maxDiskCacheBytes: Int64 = defaultDiskLimitBytes,
        diskDirectory: URL? = nil,
        customDirectory: URL? = nil
    ) {
        self.maxDiskCacheBytes = maxDiskCacheBytes
        if let diskDirectory {
            self.diskCacheDirectory = diskDirectory
        } else {
            let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.diskCacheDirectory = base.appendingPathComponent("ScrollingoIllustrations", isDirectory: true)
        }
        if let customDirectory {
            self.customImagesDirectory = customDirectory
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.customImagesDirectory = base.appendingPathComponent("ScrollingoCustomIllustrations", isDirectory: true)
        }
        try? fileManager.createDirectory(at: self.diskCacheDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: self.customImagesDirectory, withIntermediateDirectories: true)

        #if canImport(UIKit)
        memoryCache.countLimit = 90
        memoryCache.totalCostLimit = memoryLimitBytes
        #endif
    }

    public func safeCacheFilename(for senseKey: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let sanitized = senseKey.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        return "\(Self.cacheVersion)_" + String(sanitized) + ".png"
    }

    public func legacySafeCacheFilename(for senseKey: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let sanitized = senseKey.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        return String(sanitized) + ".png"
    }

    #if canImport(UIKit)
    private func bitmapCost(for image: UIImage) -> Int {
        let width = Int(image.size.width * image.scale)
        let height = Int(image.size.height * image.scale)
        return max(1024, width * height * 4)
    }

    public func cachedMemoryImage(forKey key: String) -> UIImage? {
        memoryCache.object(forKey: key as NSString)
    }

    public func storeMemoryImage(_ image: UIImage, forKey key: String) {
        memoryCache.setObject(image, forKey: key as NSString, cost: bitmapCost(for: image))
    }

    public func removeMemoryImage(forKey key: String) {
        memoryCache.removeObject(forKey: key as NSString)
    }

    public func clearMemory() {
        memoryCache.removeAllObjects()
    }

    public func loadDiskImage(forKey senseKey: String) -> UIImage? {
        let primaryURL = diskCacheDirectory.appendingPathComponent(safeCacheFilename(for: senseKey))
        if let data = try? Data(contentsOf: primaryURL), let img = UIImage(data: data) {
            storeMemoryImage(img, forKey: senseKey)
            return img
        }
        let legacyURL = diskCacheDirectory.appendingPathComponent(legacySafeCacheFilename(for: senseKey))
        if let data = try? Data(contentsOf: legacyURL), let img = UIImage(data: data) {
            storeMemoryImage(img, forKey: senseKey)
            return img
        }
        return nil
    }

    public func saveDiskImage(_ image: UIImage, forKey senseKey: String) {
        guard let pngData = image.pngData() else { return }
        let diskURL = diskCacheDirectory.appendingPathComponent(safeCacheFilename(for: senseKey))
        lock.lock()
        try? pngData.write(to: diskURL, options: .atomic)
        lock.unlock()
        enforceDiskCacheLimit()
    }
    #endif

    public func diskCacheSizeBytes() -> Int64 {
        lock.lock()
        defer { lock.unlock() }
        guard let files = try? fileManager.contentsOfDirectory(
            at: diskCacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }

        var total: Int64 = 0
        for url in files {
            if let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
               let fileSize = values.fileSize {
                total += Int64(fileSize)
            }
        }
        return total
    }

    @discardableResult
    public func enforceDiskCacheLimit(maxBytes: Int64? = nil) -> Int {
        let limit = maxBytes ?? maxDiskCacheBytes
        guard limit >= 0 else { return 0 }

        lock.lock()
        defer { lock.unlock() }

        guard let files = try? fileManager.contentsOfDirectory(
            at: diskCacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
        ) else { return 0 }

        struct CachedEntry {
            let url: URL
            let size: Int64
            let modifiedAt: Date
        }

        var entries: [CachedEntry] = []
        var totalSize: Int64 = 0
        for url in files {
            let vals = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let size = Int64(vals?.fileSize ?? 0)
            let modified = vals?.contentModificationDate ?? .distantPast
            totalSize += size
            entries.append(CachedEntry(url: url, size: size, modifiedAt: modified))
        }

        guard totalSize > limit else { return 0 }
        entries.sort { $0.modifiedAt < $1.modifiedAt }

        var removedCount = 0
        for entry in entries {
            if totalSize <= limit { break }
            try? fileManager.removeItem(at: entry.url)
            totalSize -= entry.size
            removedCount += 1
        }
        return removedCount
    }

    public func cleanupUnusedCacheFiles(retainingSenseKeys: Set<String>) {
        var retainedFilenames = Set<String>()
        for key in retainingSenseKeys {
            retainedFilenames.insert(safeCacheFilename(for: key))
            retainedFilenames.insert(legacySafeCacheFilename(for: key))
        }
        lock.lock()
        defer { lock.unlock() }
        if let files = try? fileManager.contentsOfDirectory(at: diskCacheDirectory, includingPropertiesForKeys: nil) {
            for url in files where !retainedFilenames.contains(url.lastPathComponent) {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    public func clearGeneratedDiskCache() {
        #if canImport(UIKit)
        clearMemory()
        #endif
        lock.lock()
        defer { lock.unlock() }
        if let files = try? fileManager.contentsOfDirectory(at: diskCacheDirectory, includingPropertiesForKeys: nil) {
            for url in files {
                try? fileManager.removeItem(at: url)
            }
        }
    }
}

/// Dịch vụ quản lý hình minh họa từ vựng trực quan cho Scrollingo (V21.0 & V26.2 §4):
/// - Gắn chặt hình minh họa theo từng `WordSense` (cô lập tuyệt đối đa nghĩa như `book` noun vs verb, `bank` ngân hàng vs bờ sông).
/// - Không tạo lại ảnh mỗi lần mở từ; tải/vẽ bất đồng bộ theo nhu cầu và khử request trùng theo `senseKey`.
/// - Hỗ trợ ảnh người dùng tự chọn (`ScrollingoCustomIllustrations`) và fallback tối giản khi thiếu ảnh.
@MainActor
public final class VocabularyIllustrationService: ObservableObject {
    public static let shared = VocabularyIllustrationService()

    public let cache: VocabularyIllustrationCache

    /// Bộ đếm số lần render mới theo `senseKey` (phục vụ kiểm thử hiệu năng cache)
    public private(set) var renderCountByKey: [String: Int] = [:]
    public private(set) var cacheHitCount: Int = 0
    public private(set) var deduplicatedRequestCount: Int = 0

    #if canImport(UIKit)
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]
    #endif
    private let fileManager = FileManager.default

    public init(cache: VocabularyIllustrationCache = VocabularyIllustrationCache()) {
        self.cache = cache
    }

    // MARK: - Directories

    private var diskCacheDirectory: URL {
        cache.diskCacheDirectory
    }

    private var customImagesDirectory: URL {
        cache.customImagesDirectory
    }

    private func safeCacheFilename(for senseKey: String) -> String {
        cache.safeCacheFilename(for: senseKey)
    }

    // MARK: - 1. WordSense Descriptor Resolution (§3, §4, §7)

    public func descriptor(for word: VocabularyWord) -> WordIllustrationDescriptor {
        resolveDescriptor(
            term: word.word,
            partOfSpeech: word.partOfSpeech,
            vietnameseMeaning: word.vietnameseMeaning,
            explicitSenseIdentifier: word.senseIdentifier,
            senseKey: word.effectiveSenseKey,
            hasCustomPhoto: word.customIllustrationFilename != nil
        )
    }

    public func descriptor(forSense sense: SampleVocabularySeeder.WordSenseSuggestion, term: String) -> WordIllustrationDescriptor {
        let cleanTerm = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanPOS = sense.partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let key = sense.senseIdentifier ?? "\(cleanTerm).\(cleanPOS).\(stableSlug(for: sense.vietnameseMeaning))"
        return resolveDescriptor(
            term: term,
            partOfSpeech: sense.partOfSpeech,
            vietnameseMeaning: sense.vietnameseMeaning,
            explicitSenseIdentifier: sense.senseIdentifier,
            senseKey: key,
            hasCustomPhoto: false
        )
    }

    private func stableSlug(for text: String) -> String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(format: "%08llx", hash & 0xFFFF_FFFF)
    }

    private func resolveDescriptor(
        term: String,
        partOfSpeech: String,
        vietnameseMeaning: String,
        explicitSenseIdentifier: String?,
        senseKey: String,
        hasCustomPhoto: Bool
    ) -> WordIllustrationDescriptor {
        let cleanTerm = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanPOS = partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanMeaning = vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let source: IllustrationSourceType = hasCustomPhoto ? .userCustomPhoto : .curatedBuiltIn

        // 1. Cô lập đa nghĩa chính xác theo senseIdentifier / meaning (TC08)
        if cleanTerm == "book" {
            if explicitSenseIdentifier == "book.verb.1" || cleanPOS == "verb" || cleanMeaning.contains("đặt") || cleanMeaning.contains("vé") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .action,
                    sourceType: source,
                    primarySymbol: "calendar.badge.checkmark",
                    secondarySymbol: "ticket.fill",
                    pastelBackgroundHex: 0xE0F2FE,
                    accentHex: 0x0284C7,
                    badgeEmoji: "🎟️",
                    captionLabel: "Đặt chỗ trước"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .concreteObject,
                sourceType: source,
                primarySymbol: "book.closed.fill",
                secondarySymbol: "sparkles",
                pastelBackgroundHex: 0xDCFCE7,
                accentHex: 0x16A34A,
                badgeEmoji: "📖",
                captionLabel: "Quyển sách"
            )
        }

        if cleanTerm == "bank" {
            if cleanMeaning.contains("sông") || cleanMeaning.contains("bờ") || cleanMeaning.contains("suối") || explicitSenseIdentifier == "bank.noun.river" {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "water.waves",
                    secondarySymbol: "leaf.fill",
                    pastelBackgroundHex: 0xCCFBF1,
                    accentHex: 0x0D9488,
                    badgeEmoji: "🌿",
                    captionLabel: "Bờ sông"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .concreteObject,
                sourceType: source,
                primarySymbol: "building.columns.fill",
                secondarySymbol: "dollarsign.circle.fill",
                pastelBackgroundHex: 0xFEF3C7,
                accentHex: 0xD97706,
                badgeEmoji: "🏦",
                captionLabel: "Ngân hàng"
            )
        }

        if cleanTerm == "appointment" {
            if explicitSenseIdentifier == "appointment.noun.2" || cleanMeaning.contains("bổ nhiệm") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .feelingOrAttribute,
                    sourceType: source,
                    primarySymbol: "rosette",
                    secondarySymbol: "briefcase.fill",
                    pastelBackgroundHex: 0xEDE9FE,
                    accentHex: 0x7C3AED,
                    badgeEmoji: "🎖️",
                    captionLabel: "Bổ nhiệm"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .concreteObject,
                sourceType: source,
                primarySymbol: "calendar.circle.fill",
                secondarySymbol: "clock.fill",
                pastelBackgroundHex: 0xFFE4E6,
                accentHex: 0xE11D48,
                badgeEmoji: "📅",
                captionLabel: "Cuộc hẹn"
            )
        }

        if cleanTerm == "design" {
            if cleanPOS == "noun" || explicitSenseIdentifier == "design.noun.1" {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "swatchpalette.fill",
                    secondarySymbol: "paintbrush.fill",
                    pastelBackgroundHex: 0xFCE7F3,
                    accentHex: 0xDB2777,
                    badgeEmoji: "🎨",
                    captionLabel: "Kiểu dáng"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .action,
                sourceType: source,
                primarySymbol: "pencil.and.ruler.fill",
                secondarySymbol: "sparkles",
                pastelBackgroundHex: 0xEDE9FE,
                accentHex: 0x6366F1,
                badgeEmoji: "📐",
                captionLabel: "Thiết kế"
            )
        }

        if cleanTerm == "plant" {
            if cleanMeaning.contains("nhà máy") || cleanMeaning.contains("xưởng") || cleanMeaning.contains("công nghiệp") || explicitSenseIdentifier == "plant.noun.factory" {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "building.2.fill",
                    secondarySymbol: "gearshape.fill",
                    pastelBackgroundHex: 0xE2E8F0,
                    accentHex: 0x475569,
                    badgeEmoji: "🏭",
                    captionLabel: "Nhà máy"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .concreteObject,
                sourceType: source,
                primarySymbol: "leaf.fill",
                secondarySymbol: "sun.max.fill",
                pastelBackgroundHex: 0xDCFCE7,
                accentHex: 0x16A34A,
                badgeEmoji: "🌿",
                captionLabel: "Cây trồng"
            )
        }

        if cleanTerm == "fine" {
            if cleanMeaning.contains("phạt") || cleanMeaning.contains("tiền phạt") || explicitSenseIdentifier == "fine.noun.penalty" {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "doc.text.fill",
                    secondarySymbol: "exclamationmark.circle.fill",
                    pastelBackgroundHex: 0xFEE2E2,
                    accentHex: 0xE11D48,
                    badgeEmoji: "🧾",
                    captionLabel: "Tiền phạt"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .feelingOrAttribute,
                sourceType: source,
                primarySymbol: "hand.thumbsup.fill",
                secondarySymbol: "sparkles",
                pastelBackgroundHex: 0xFEF9C3,
                accentHex: 0xD97706,
                badgeEmoji: "👍",
                captionLabel: "Ổn thỏa"
            )
        }

        if cleanTerm == "share" {
            if cleanPOS.contains("verb") || cleanPOS.contains("động từ") || cleanMeaning.contains("chia sẻ") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .action,
                    sourceType: source,
                    primarySymbol: "square.and.arrow.up.fill",
                    secondarySymbol: "person.2.fill",
                    pastelBackgroundHex: 0xE0F2FE,
                    accentHex: 0x0284C7,
                    badgeEmoji: "🤝",
                    captionLabel: "Chia sẻ"
                )
            }
            if cleanPOS.contains("noun") || cleanPOS.contains("danh từ") || cleanMeaning.contains("cổ phần") || cleanMeaning.contains("cổ phiếu") || cleanMeaning.contains("phần") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "chart.pie.fill",
                    secondarySymbol: "banknote.fill",
                    pastelBackgroundHex: 0xDCFCE7,
                    accentHex: 0x16A34A,
                    badgeEmoji: "📊",
                    captionLabel: "Cổ phần"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .abstractConcept,
                sourceType: hasCustomPhoto ? .userCustomPhoto : .contextualFallback,
                primarySymbol: "sparkles",
                secondarySymbol: nil,
                pastelBackgroundHex: 0xFAF6EC,
                accentHex: 0xE3C57F,
                badgeEmoji: "✨",
                captionLabel: "",
                isIllustratable: hasCustomPhoto
            )
        }

        if cleanTerm == "bill" {
            if cleanMeaning.contains("dự luật") || cleanMeaning.contains("luật") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "doc.text.fill",
                    secondarySymbol: "building.columns.fill",
                    pastelBackgroundHex: 0xE0E7FF,
                    accentHex: 0x4338CA,
                    badgeEmoji: "📜",
                    captionLabel: "Dự luật"
                )
            }
            if cleanMeaning.contains("hóa đơn") || cleanMeaning.contains("tiền") || cleanMeaning.contains("tính tiền") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "doc.plaintext.fill",
                    secondarySymbol: "dollarsign.circle.fill",
                    pastelBackgroundHex: 0xFEF3C7,
                    accentHex: 0xD97706,
                    badgeEmoji: "🧾",
                    captionLabel: "Hóa đơn"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .abstractConcept,
                sourceType: hasCustomPhoto ? .userCustomPhoto : .contextualFallback,
                primarySymbol: "sparkles",
                secondarySymbol: nil,
                pastelBackgroundHex: 0xFAF6EC,
                accentHex: 0xE3C57F,
                badgeEmoji: "✨",
                captionLabel: "",
                isIllustratable: hasCustomPhoto
            )
        }

        if cleanTerm == "train" {
            if cleanPOS.contains("verb") || cleanPOS.contains("động từ") || cleanMeaning.contains("tập") || cleanMeaning.contains("đào tạo") || cleanMeaning.contains("huấn luyện") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .action,
                    sourceType: source,
                    primarySymbol: "figure.run.circle.fill",
                    secondarySymbol: "stopwatch.fill",
                    pastelBackgroundHex: 0xD1FAE5,
                    accentHex: 0x059669,
                    badgeEmoji: "🏃",
                    captionLabel: "Tập luyện"
                )
            }
            if cleanPOS.contains("noun") || cleanPOS.contains("danh từ") || cleanMeaning.contains("tàu") || cleanMeaning.contains("xe lửa") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "tram.fill",
                    secondarySymbol: "sparkles",
                    pastelBackgroundHex: 0xE0F2FE,
                    accentHex: 0x0284C7,
                    badgeEmoji: "🚆",
                    captionLabel: "Tàu hỏa"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .abstractConcept,
                sourceType: hasCustomPhoto ? .userCustomPhoto : .contextualFallback,
                primarySymbol: "sparkles",
                secondarySymbol: nil,
                pastelBackgroundHex: 0xFAF6EC,
                accentHex: 0xE3C57F,
                badgeEmoji: "✨",
                captionLabel: "",
                isIllustratable: hasCustomPhoto
            )
        }

        if cleanTerm == "park" {
            if cleanPOS.contains("verb") || cleanPOS.contains("động từ") || cleanMeaning.contains("đỗ") || cleanMeaning.contains("đậu") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .action,
                    sourceType: source,
                    primarySymbol: "parkingsign.circle.fill",
                    secondarySymbol: "car.fill",
                    pastelBackgroundHex: 0xE0F2FE,
                    accentHex: 0x0284C7,
                    badgeEmoji: "🅿️",
                    captionLabel: "Đỗ xe"
                )
            }
            if cleanPOS.contains("noun") || cleanPOS.contains("danh từ") || cleanMeaning.contains("công viên") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "tree.fill",
                    secondarySymbol: "sun.max.fill",
                    pastelBackgroundHex: 0xDCFCE7,
                    accentHex: 0x16A34A,
                    badgeEmoji: "🌳",
                    captionLabel: "Công viên"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .abstractConcept,
                sourceType: hasCustomPhoto ? .userCustomPhoto : .contextualFallback,
                primarySymbol: "sparkles",
                secondarySymbol: nil,
                pastelBackgroundHex: 0xFAF6EC,
                accentHex: 0xE3C57F,
                badgeEmoji: "✨",
                captionLabel: "",
                isIllustratable: hasCustomPhoto
            )
        }

        if cleanTerm == "home" {
            if cleanMeaning.contains("đội nhà") || cleanMeaning.contains("sân nhà") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .feelingOrAttribute,
                    sourceType: source,
                    primarySymbol: "sportscourt.fill",
                    secondarySymbol: "flag.fill",
                    pastelBackgroundHex: 0xDCFCE7,
                    accentHex: 0x16A34A,
                    badgeEmoji: "🏟️",
                    captionLabel: "Sân nhà"
                )
            }
            if cleanPOS.contains("noun") || cleanPOS.contains("danh từ") || cleanMeaning.contains("nhà") || cleanMeaning.contains("gia đình") {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: .concreteObject,
                    sourceType: source,
                    primarySymbol: "house.fill",
                    secondarySymbol: "sparkles",
                    pastelBackgroundHex: 0xFFEDD5,
                    accentHex: 0xEA580C,
                    badgeEmoji: "🏠",
                    captionLabel: "Nhà"
                )
            }
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: .abstractConcept,
                sourceType: hasCustomPhoto ? .userCustomPhoto : .contextualFallback,
                primarySymbol: "sparkles",
                secondarySymbol: nil,
                pastelBackgroundHex: 0xFAF6EC,
                accentHex: 0xE3C57F,
                badgeEmoji: "✨",
                captionLabel: "",
                isIllustratable: hasCustomPhoto
            )
        }

        // 2. Kho minh họa cute kawaii pastel theo chủ thể & hành động (§3 & §5)
        let curatedDescriptors: [String: (VocabularyVisualKind, String, String?, UInt32, UInt32, String)] = [
            "apple": (.concreteObject, "applelogo", "leaf.fill", 0xFFE4E6, 0xE11D48, "🍎"),
            "ice cream": (.concreteObject, "birthday.cake.fill", "sparkles", 0xFCE7F3, 0xEC4899, "🍦"),
            "chair": (.concreteObject, "chair.lounge.fill", "sparkles", 0xFEF3C7, 0xD97706, "🪑"),
            "balcony": (.concreteObject, "sun.horizon.fill", "leaf.fill", 0xFEF9C3, 0xCA8A04, "🌇"),
            "doctor": (.concreteObject, "stethoscope", "heart.fill", 0xDBEAFE, 0x2563EB, "🩺"),
            "car": (.concreteObject, "car.fill", "wind", 0xE0F2FE, 0x0284C7, "🚗"),
            "house": (.concreteObject, "house.fill", "heart.fill", 0xFEF3C7, 0xD97706, "🏡"),
            "water": (.concreteObject, "drop.fill", "bubbles.and.sparkles.fill", 0xE0F2FE, 0x0EA5E9, "💧"),
            "furniture": (.concreteObject, "sofa.fill", "lamp.table.fill", 0xFFEDD5, 0xEA580C, "🛋️"),
            "computer": (.concreteObject, "laptopcomputer", "sparkles", 0xE0E7FF, 0x4F46E5, "💻"),
            "laptop": (.concreteObject, "laptopcomputer", "wifi", 0xE0F2FE, 0x0284C7, "💻"),
            "teacher": (.concreteObject, "person.crop.rectangle.stack.fill", "book.fill", 0xFEF3C7, 0xD97706, "👩‍🏫"),
            "student": (.concreteObject, "graduationcap.fill", "pencil", 0xE0F2FE, 0x2563EB, "🎓"),
            "hospital": (.concreteObject, "cross.case.fill", "heart.fill", 0xFEE2E2, 0xDC2626, "🏥"),
            "medicine": (.concreteObject, "pills.fill", "cross.fill", 0xDCFCE7, 0x16A34A, "💊"),
            "vaccine": (.concreteObject, "syringe.fill", "checkmark.shield.fill", 0xE0F2FE, 0x0284C7, "💉"),
            "disease": (.feelingOrAttribute, "facemask.fill", "thermometer.medium", 0xFFE4E6, 0xE11D48, "🤒"),
            "cold": (.feelingOrAttribute, "snowflake", "thermometer.snowflake", 0xE0F2FE, 0x0284C7, "🥶"),
            "architect": (.concreteObject, "building.2.crop.circle.fill", "ruler.fill", 0xE0E7FF, 0x4338CA, "🏛️"),
            "building": (.concreteObject, "building.2.fill", "sun.max.fill", 0xDBEAFE, 0x1D4ED8, "🏢"),
            "factory": (.concreteObject, "building.2.fill", "gearshape.2.fill", 0xE2E8F0, 0x475569, "🏭"),
            "museum": (.concreteObject, "building.columns.fill", "sparkles", 0xFCE7F3, 0xDB2777, "🏛️"),
            "library": (.concreteObject, "books.vertical.fill", "bookmark.fill", 0xDBEAFE, 0x2563EB, "📚"),
            "hairdryer": (.concreteObject, "wind", "bolt.fill", 0xFCE7F3, 0xDB2777, "💨"),
            "hello": (.action, "hand.wave.fill", "face.smiling.inverse", 0xFEF9C3, 0xD97706, "👋"),
            "invoice": (.concreteObject, "doc.text.fill", "dollarsign.circle.fill", 0xDCFCE7, 0x15803D, "🧾"),
            "deadline": (.concreteObject, "alarm.fill", "flame.fill", 0xFFEDD5, 0xEA580C, "⏰"),
            "reliable": (.feelingOrAttribute, "checkmark.shield.fill", "hand.thumbsup.fill", 0xDCFCE7, 0x059669, "🤝"),
            "negotiate": (.action, "person.2.fill", "bubble.left.and.bubble.right.fill", 0xE0E7FF, 0x4F46E5, "🤝"),
            "improve": (.action, "chart.line.uptrend.xyaxis", "sparkles", 0xDCFCE7, 0x16A34A, "📈"),
            "efficient": (.feelingOrAttribute, "bolt.circle.fill", "timer", 0xFEF3C7, 0xD97706, "⚡️"),
            "sustainable": (.feelingOrAttribute, "leaf.circle.fill", "globe.americas.fill", 0xCCFBF1, 0x0D9488, "🌱"),
            "recycle": (.action, "arrow.3.trianglepath", "leaf.fill", 0xDCFCE7, 0x16A34A, "♻️"),
            "solar": (.concreteObject, "sun.max.fill", "bolt.fill", 0xFEF9C3, 0xF59E0B, "☀️"),
            "battery": (.concreteObject, "battery.100percent.bolt", "bolt.fill", 0xDCFCE7, 0x16A34A, "🔋"),
            "forest": (.concreteObject, "tree.fill", "leaf.fill", 0xDCFCE7, 0x15803D, "🌲"),
            "ocean": (.concreteObject, "water.waves", "drop.fill", 0xCFFAFE, 0x0891B2, "🌊"),
            "river": (.concreteObject, "water.waves", "leaf.fill", 0xCCFBF1, 0x0D9488, "🏞️"),
            "bus": (.concreteObject, "bus.fill", "signpost.right.fill", 0xFEF3C7, 0xD97706, "🚌"),
            "bicycle": (.concreteObject, "bicycle", "wind", 0xD1FAE5, 0x059669, "🚲"),
            "wallet": (.concreteObject, "wallet.bifold.fill", "dollarsign.circle.fill", 0xFEF3C7, 0xD97706, "👛"),
            "money": (.concreteObject, "banknote.fill", "dollarsign.circle.fill", 0xDCFCE7, 0x16A34A, "💵"),
            "salary": (.concreteObject, "banknote.fill", "briefcase.fill", 0xDCFCE7, 0x059669, "💰"),
            "office": (.concreteObject, "briefcase.fill", "building.2.fill", 0xEDE9FE, 0x6366F1, "🏢"),
            "contract": (.concreteObject, "doc.richtext.fill", "pencil.and.outline", 0xE0E7FF, 0x4338CA, "📝"),
            "passport": (.concreteObject, "book.closed.fill", "globe.asia.australia.fill", 0xDBEAFE, 0x2563EB, "🛂"),
            "airport": (.concreteObject, "airplane.circle.fill", "suitcase.rolling.fill", 0xE0F2FE, 0x0284C7, "🛫"),
            "phone": (.concreteObject, "iphone", "bubble.left.fill", 0xE0E7FF, 0x4F46E5, "📱"),
            "internet": (.concreteObject, "wifi", "globe.americas.fill", 0xE0F2FE, 0x0284C7, "🌐"),
            "camera": (.concreteObject, "camera.fill", "sparkles", 0xFCE7F3, 0xDB2777, "📷"),
            "newspaper": (.concreteObject, "newspaper.fill", "megaphone.fill", 0xFEF3C7, 0xD97706, "📰"),
            "microscope": (.concreteObject, "microscope.fill", "sparkles", 0xE0E7FF, 0x4338CA, "🔬"),
            "exercise": (.action, "figure.run.circle.fill", "heart.fill", 0xD1FAE5, 0x10B981, "🏃"),
            "family": (.concreteObject, "figure.2.and.child.holdinghands", "heart.fill", 0xFFE4E6, 0xF43F5E, "👨‍👩‍👧"),
            "analyze": (.action, "magnifyingglass.circle.fill", "chart.bar.fill", 0xE0E7FF, 0x4338CA, "🔍"),
            "stress": (.feelingOrAttribute, "brain.head.profile", "bolt.heart.fill", 0xFFE4E6, 0xE11D48, "😣"),
            "affect": (.action, "waveform.path.ecg", "arrow.triangle.2.circlepath", 0xEDE9FE, 0x7C3AED, "🌊"),
            "advice": (.concreteObject, "lightbulb.fill", "bubble.left.fill", 0xFEF9C3, 0xCA8A04, "💡"),
            "run": (.action, "figure.run", "wind", 0xE0F2FE, 0x0284C7, "🏃"),
            "repair": (.action, "wrench.and.screwdriver.fill", "sparkles", 0xFFEDD5, 0xEA580C, "🛠️"),
            "happy": (.feelingOrAttribute, "face.smiling.inverse", "heart.fill", 0xFEF9C3, 0xEAB308, "😊"),
            "nervous": (.feelingOrAttribute, "heart.text.square.fill", "exclamationmark.circle.fill", 0xFFE4E6, 0xE11D48, "😰"),
            "travel": (.action, "airplane.departure", "suitcase.rolling.fill", 0xE0F2FE, 0x0284C7, "✈️"),
            "revenue": (.concreteObject, "banknote.fill", "chart.line.uptrend.xyaxis", 0xDCFCE7, 0x16A34A, "💰"),
            "nutrition": (.concreteObject, "carrot.fill", "heart.fill", 0xFFEDD5, 0xEA580C, "🥗"),
            "symptom": (.feelingOrAttribute, "stethoscope.circle.fill", "thermometer.high", 0xFFE4E6, 0xE11D48, "🩺"),
            "strategy": (.action, "map.fill", "flag.checkered", 0xEDE9FE, 0x6D28D9, "🧭"),
            "agenda": (.concreteObject, "list.bullet.clipboard.fill", "calendar", 0xE0F2FE, 0x2563EB, "📋"),
            "database": (.concreteObject, "cylinder.split.1x2.fill", "server.rack", 0xE0E7FF, 0x4F46E5, "🗄️"),
            "algorithm": (.concreteObject, "cpu.fill", "flowchart.fill", 0xEDE9FE, 0x6366F1, "⚙️"),
            "newsagent": (.concreteObject, "storefront.fill", "newspaper.fill", 0xFFEDD5, 0xEA580C, "🏪"),
            "shop": (.concreteObject, "storefront.fill", "bag.fill", 0xFEF3C7, 0xD97706, "🛍️"),
            "store": (.concreteObject, "storefront.fill", "cart.fill", 0xE0F2FE, 0x0284C7, "🏪"),
            "market": (.concreteObject, "basket.fill", "tag.fill", 0xDCFCE7, 0x16A34A, "🛒"),
            "supermarket": (.concreteObject, "cart.fill", "bag.fill", 0xDCFCE7, 0x15803D, "🛒"),
            "urbanisation": (.concreteObject, "building.2.crop.circle.fill", "tram.fill", 0xE0F2FE, 0x0284C7, "🏙️"),
            "urbanization": (.concreteObject, "building.2.crop.circle.fill", "tram.fill", 0xE0F2FE, 0x0284C7, "🏙️"),
            "urban sprawl": (.concreteObject, "map.fill", "building.2.fill", 0xFEF3C7, 0xD97706, "🗺️"),
            "megacity": (.concreteObject, "building.2.fill", "sparkles", 0xDBEAFE, 0x1D4ED8, "🌆"),
            "metropolis": (.concreteObject, "building.columns.fill", "building.2.fill", 0xE0E7FF, 0x4F46E5, "🏛️"),
            "suburb": (.concreteObject, "house.and.flag.fill", "leaf.fill", 0xDCFCE7, 0x16A34A, "🏡"),
            "outskirts": (.concreteObject, "road.lanes", "tree.fill", 0xD1FAE5, 0x059669, "🛣️"),
            "city centre": (.concreteObject, "building.2.fill", "mappin.and.ellipse", 0xE0F2FE, 0x0284C7, "📍"),
            "commute": (.action, "tram.fill", "clock.fill", 0xE0F2FE, 0x0284C7, "🚇"),
            "school": (.concreteObject, "graduationcap.fill", "book.closed.fill", 0xDBEAFE, 0x2563EB, "🏫"),
            "university": (.concreteObject, "graduationcap.fill", "building.columns.fill", 0xE0E7FF, 0x4338CA, "🎓"),
            "bookshop": (.concreteObject, "books.vertical.fill", "storefront.fill", 0xFEF3C7, 0xD97706, "📚"),
            "cafe": (.concreteObject, "cup.and.saucer.fill", "sparkles", 0xFFEDD5, 0xEA580C, "☕️"),
            "restaurant": (.concreteObject, "fork.knife", "flame.fill", 0xFFE4E6, 0xE11D48, "🍽️"),
            "garden": (.concreteObject, "leaf.fill", "camera.macro", 0xDCFCE7, 0x15803D, "🌷"),
            "bridge": (.concreteObject, "water.waves", "road.lanes", 0xE0F2FE, 0x0284C7, "🌉"),
            "weather": (.concreteObject, "cloud.sun.fill", "wind", 0xE0F2FE, 0x0EA5E9, "🌤️"),
            "climate": (.concreteObject, "thermometer.sun.fill", "globe.americas.fill", 0xFEF3C7, 0xEA580C, "🌍"),
            "pollution": (.concreteObject, "smoke.fill", "aqi.high", 0xE2E8F0, 0x475569, "🌫️"),
            "energy": (.concreteObject, "bolt.fill", "sun.max.fill", 0xFEF9C3, 0xF59E0B, "⚡️"),
            "farm": (.concreteObject, "carrot.fill", "sun.max.fill", 0xDCFCE7, 0x16A34A, "🌾"),
            "food": (.concreteObject, "fork.knife.circle.fill", "heart.fill", 0xFFEDD5, 0xEA580C, "🥗"),
            "fruit": (.concreteObject, "leaf.fill", "sparkles", 0xFFE4E6, 0xE11D48, "🍓"),
            "music": (.concreteObject, "music.note.list", "headphones", 0xFCE7F3, 0xDB2777, "🎵"),
            "art": (.concreteObject, "paintpalette.fill", "paintbrush.fill", 0xFCE7F3, 0xEC4899, "🎨"),
            "film": (.concreteObject, "film.fill", "play.circle.fill", 0xEDE9FE, 0x7C3AED, "🎬"),
            "media": (.concreteObject, "tv.fill", "megaphone.fill", 0xE0E7FF, 0x4F46E5, "📺"),
            "court": (.concreteObject, "scalemass.fill", "building.columns.fill", 0xE0E7FF, 0x4338CA, "⚖️"),
            "judge": (.concreteObject, "scalemass.fill", "person.fill.checkmark", 0xEDE9FE, 0x6D28D9, "⚖️"),
            "police": (.concreteObject, "shield.lefthalf.filled", "star.fill", 0xDBEAFE, 0x1D4ED8, "🚓"),
            "law": (.concreteObject, "book.closed.fill", "scalemass.fill", 0xE0E7FF, 0x4338CA, "📜"),
            "government": (.concreteObject, "building.columns.fill", "flag.fill", 0xDBEAFE, 0x1D4ED8, "🏛️"),
            "vote": (.action, "checkmark.seal.fill", "hand.raised.fill", 0xDCFCE7, 0x16A34A, "🗳️"),
            "tax": (.concreteObject, "percent", "doc.text.fill", 0xFEF3C7, 0xD97706, "🧾"),
            "budget": (.concreteObject, "chart.pie.fill", "dollarsign.circle.fill", 0xDCFCE7, 0x059669, "📊"),
            "trade": (.action, "globe.asia.australia.fill", "shippingbox.fill", 0xE0F2FE, 0x0284C7, "🚢"),
            "ship": (.concreteObject, "ferry.fill", "water.waves", 0xE0F2FE, 0x0284C7, "🚢"),
            "plane": (.concreteObject, "airplane", "cloud.fill", 0xE0F2FE, 0x0EA5E9, "✈️"),
            "hotel": (.concreteObject, "bed.double.fill", "key.fill", 0xFCE7F3, 0xDB2777, "🏨"),
            "tourist": (.concreteObject, "suitcase.rolling.fill", "camera.fill", 0xFFEDD5, 0xEA580C, "🧳"),
            "beach": (.concreteObject, "beach.umbrella.fill", "sun.max.fill", 0xFEF9C3, 0x0EA5E9, "🏖️"),
            "mountain": (.concreteObject, "mountain.2.fill", "cloud.fill", 0xDCFCE7, 0x0D9488, "🏔️"),
            "globe": (.concreteObject, "globe.americas.fill", "sparkles", 0xE0F2FE, 0x0284C7, "🌎"),
            "earth": (.concreteObject, "globe.americas.fill", "leaf.fill", 0xDCFCE7, 0x16A34A, "🌍"),
            "friend": (.concreteObject, "person.2.fill", "heart.fill", 0xFFE4E6, 0xF43F5E, "🤝"),
            "team": (.concreteObject, "person.3.fill", "star.fill", 0xDBEAFE, 0x2563EB, "👥"),
            "meeting": (.concreteObject, "person.2.wave.2.fill", "calendar", 0xE0E7FF, 0x4F46E5, "📅"),
            "job": (.concreteObject, "briefcase.fill", "checkmark.circle.fill", 0xDCFCE7, 0x16A34A, "💼"),
            "career": (.concreteObject, "chart.line.uptrend.xyaxis", "briefcase.fill", 0xDBEAFE, 0x2563EB, "🚀"),
            "company": (.concreteObject, "building.2.fill", "briefcase.fill", 0xE0E7FF, 0x4338CA, "🏢"),
            "email": (.concreteObject, "envelope.fill", "paperplane.fill", 0xE0F2FE, 0x0284C7, "✉️"),
            "message": (.concreteObject, "bubble.left.and.bubble.right.fill", "paperplane.fill", 0xDCFCE7, 0x16A34A, "💬"),
            "language": (.concreteObject, "character.bubble.fill", "globe", 0xE0F2FE, 0x2563EB, "🗣️"),
            "speech": (.action, "waveform", "mic.fill", 0xEDE9FE, 0x7C3AED, "🎙️"),
            "news": (.concreteObject, "newspaper.fill", "megaphone.fill", 0xFEF3C7, 0xD97706, "📰"),
            "robot": (.concreteObject, "cpu.fill", "sparkles", 0xE0E7FF, 0x4F46E5, "🤖"),
            "software": (.concreteObject, "app.badge.fill", "laptopcomputer", 0xE0F2FE, 0x0284C7, "💻"),
            "network": (.concreteObject, "network", "wifi", 0xDBEAFE, 0x2563EB, "🌐"),
            "security": (.concreteObject, "lock.shield.fill", "checkmark.seal.fill", 0xDCFCE7, 0x16A34A, "🛡️"),
            "clock": (.concreteObject, "clock.fill", "alarm.fill", 0xFEF3C7, 0xEA580C, "🕒"),
            "sleep": (.action, "moon.stars.fill", "bed.double.fill", 0xEDE9FE, 0x6D28D9, "😴"),
            "diet": (.concreteObject, "carrot.fill", "apple.logo", 0xDCFCE7, 0x16A34A, "🥗"),
            "fitness": (.action, "figure.strengthtraining.traditional", "heart.fill", 0xD1FAE5, 0x10B981, "💪"),
            "clinic": (.concreteObject, "stethoscope", "cross.case.fill", 0xFFE4E6, 0xE11D48, "🩺"),
            "pharmacy": (.concreteObject, "pills.fill", "cross.fill", 0xDCFCE7, 0x16A34A, "💊"),
            "achieve": (.action, "trophy.fill", "sparkles", 0xFEF9C3, 0xEA580C, "🏆"),
            "journey": (.action, "map.fill", "airplane", 0xE0F2FE, 0x0284C7, "🧭"),
            "conversation": (.action, "bubble.left.and.bubble.right.fill", "sparkles", 0xDCFCE7, 0x16A34A, "💬"),
            "express": (.action, "quote.bubble.fill", "waveform", 0xE0F2FE, 0x2563EB, "🗣️"),
            "clarify": (.action, "lightbulb.fill", "magnifyingglass", 0xFEF9C3, 0xD97706, "💡"),
            "significant": (.feelingOrAttribute, "star.fill", "sparkles", 0xEDE9FE, 0x7C3AED, "⭐️"),
            "perspective": (.feelingOrAttribute, "binoculars.fill", "eye.fill", 0xE0E7FF, 0x4F46E5, "👀"),
            "hypothesis": (.concreteObject, "testtube.2", "lightbulb.fill", 0xE0E7FF, 0x4338CA, "🧪"),
            "criterion": (.concreteObject, "checklist", "star.fill", 0xDCFCE7, 0x059669, "📋"),
            "avoid": (.action, "hand.raised.fill", "shield.fill", 0xFFE4E6, 0xE11D48, "🚧")
        ]

        if let match = curatedDescriptors[cleanTerm] {
            return WordIllustrationDescriptor(
                senseKey: senseKey,
                word: term,
                partOfSpeech: partOfSpeech,
                vietnameseMeaning: vietnameseMeaning,
                visualKind: match.0,
                sourceType: source,
                primarySymbol: match.1,
                secondarySymbol: match.2,
                pastelBackgroundHex: match.3,
                accentHex: match.4,
                badgeEmoji: match.5,
                captionLabel: "",
                isIllustratable: true
            )
        }

        // Khớp theo từ khóa ngữ nghĩa phổ biến trên từ tiếng Anh dạng danh từ/cụm danh từ;
        // không khớp theo nghĩa tiếng Việt hoặc động từ/trạng từ/thành ngữ để tránh gán nhầm icon sai nghĩa.
        let isNonObjectPOS = cleanPOS.contains("verb")
            || cleanPOS.contains("động từ")
            || cleanPOS.contains("adv")
            || cleanPOS.contains("trạng từ")
            || cleanPOS.contains("prep")
            || cleanPOS.contains("giới từ")
            || cleanPOS.contains("conj")
            || cleanPOS.contains("liên từ")
            || cleanPOS.contains("idiom")
            || cleanPOS.contains("thành ngữ")
        let termTokens = Set(
            cleanTerm
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
        )

        if !isNonObjectPOS && !termTokens.isEmpty {
            let keywordMatches: [(keywords: [String], VocabularyVisualKind, String, String?, UInt32, UInt32, String)] = [
                (["newsagent", "store", "shop", "boutique", "stall", "kiosk"], .concreteObject, "storefront.fill", "bag.fill", 0xFFEDD5, 0xEA580C, "🏪"),
                (["city", "urban", "town", "district", "skyscraper"], .concreteObject, "building.2.fill", "tram.fill", 0xE0F2FE, 0x0284C7, "🏙️"),
                (["hospital", "clinic", "medical", "health", "patient", "doctor", "nurse"], .concreteObject, "cross.case.fill", "heart.fill", 0xFFE4E6, 0xE11D48, "🏥"),
                (["school", "student", "teacher", "exam", "degree", "lesson", "tuition"], .concreteObject, "graduationcap.fill", "book.closed.fill", 0xDBEAFE, 0x2563EB, "🎓"),
                (["water", "ocean", "sea", "marine", "flood", "rain", "river", "coast"], .concreteObject, "water.waves", "drop.fill", 0xCFFAFE, 0x0891B2, "🌊"),
                (["tree", "forest", "green", "eco", "solar", "climate", "wildlife", "habitat"], .concreteObject, "leaf.circle.fill", "sun.max.fill", 0xDCFCE7, 0x16A34A, "🌿"),
                (["car", "bus", "train", "rail", "traffic", "bicycle", "transport", "vehicle"], .concreteObject, "car.fill", "road.lanes", 0xE0F2FE, 0x0284C7, "🚗"),
                (["money", "bank", "price", "cost", "fee", "salary", "loan", "debt", "wealth", "profit"], .concreteObject, "banknote.fill", "chart.line.uptrend.xyaxis", 0xDCFCE7, 0x16A34A, "💰"),
                (["book", "read", "article", "newspaper", "magazine", "library", "novel"], .concreteObject, "books.vertical.fill", "bookmark.fill", 0xFEF3C7, 0xD97706, "📖"),
                (["computer", "digital", "cyber", "online", "screen", "internet", "device", "app"], .concreteObject, "laptopcomputer", "wifi", 0xE0E7FF, 0x4F46E5, "💻"),
                (["house", "home", "apartment", "rent", "mortgage", "shelter"], .concreteObject, "house.fill", "key.fill", 0xFFEDD5, 0xEA580C, "🏡")
            ]

            for entry in keywordMatches where entry.keywords.contains(where: { termTokens.contains($0) }) {
                return WordIllustrationDescriptor(
                    senseKey: senseKey,
                    word: term,
                    partOfSpeech: partOfSpeech,
                    vietnameseMeaning: vietnameseMeaning,
                    visualKind: entry.1,
                    sourceType: source,
                    primarySymbol: entry.2,
                    secondarySymbol: entry.3,
                    pastelBackgroundHex: entry.4,
                    accentHex: entry.5,
                    badgeEmoji: entry.6,
                    captionLabel: "",
                    isIllustratable: true
                )
            }
        }

        // Từ trừu tượng hoặc chưa có minh họa kiểm chứng (§5 & TC13):
        // Không ép vẽ hình sai nghĩa; trả `isIllustratable = false` để UI dùng fallback sạch đẹp.
        return WordIllustrationDescriptor(
            senseKey: senseKey,
            word: term,
            partOfSpeech: partOfSpeech,
            vietnameseMeaning: vietnameseMeaning,
            visualKind: .abstractConcept,
            sourceType: hasCustomPhoto ? .userCustomPhoto : .contextualFallback,
            primarySymbol: "sparkles",
            secondarySymbol: nil,
            pastelBackgroundHex: 0xFAF6EC,
            accentHex: 0xE3C57F,
            badgeEmoji: "✨",
            captionLabel: "",
            isIllustratable: hasCustomPhoto
        )
    }

    // MARK: - 2. On-Demand Image Loading, Deduplicated Async Rendering & Cache (§4)

    #if canImport(UIKit)
    /// Kiểm tra nhanh trong RAM cache (không chạm ổ đĩa hay vẽ mới) để render tức thì nếu đã có sẵn (`TC08`).
    public func cachedMemoryImageIfAvailable(for word: VocabularyWord) -> UIImage? {
        if word.isIllustrationDisabled == true || word.illustrationNeedsReview == true {
            return nil
        }
        if let filename = word.customIllustrationFilename, !filename.isEmpty {
            return cache.cachedMemoryImage(forKey: "custom:\(filename)")
        }
        return cache.cachedMemoryImage(forKey: word.effectiveSenseKey)
    }

    /// Tải hoặc dựng hình minh họa bất đồng bộ theo `WordSense` trên background thread, tự động khử request trùng (`TC09`, `TC10`, `TC18`).
    public func loadIllustrationAsync(for word: VocabularyWord) async -> UIImage? {
        if word.isIllustrationDisabled == true || word.illustrationNeedsReview == true {
            return nil
        }

        if let filename = word.customIllustrationFilename, !filename.isEmpty {
            let customKey = "custom:\(filename)"
            if let cached = cache.cachedMemoryImage(forKey: customKey) {
                cacheHitCount += 1
                return cached
            }
            if let existing = inFlightTasks[customKey] {
                deduplicatedRequestCount += 1
                return await existing.value
            }
            let fileURL = customImagesDirectory.appendingPathComponent(filename)
            let localCache = cache
            let task = Task<UIImage?, Never> {
                let loaded = await Task.detached(priority: .utility) { () -> UIImage? in
                    guard let data = try? Data(contentsOf: fileURL),
                          let img = UIImage(data: data) else {
                        return nil
                    }
                    localCache.storeMemoryImage(img, forKey: customKey)
                    return img
                }.value
                return loaded
            }
            inFlightTasks[customKey] = task
            let image = await task.value
            inFlightTasks[customKey] = nil
            return image
        }

        let desc = descriptor(for: word)
        guard desc.isIllustratable else { return nil }
        let key = desc.senseKey

        if let memCached = cache.cachedMemoryImage(forKey: key) {
            cacheHitCount += 1
            return memCached
        }

        if let existingTask = inFlightTasks[key] {
            deduplicatedRequestCount += 1
            return await existingTask.value
        }

        let localCache = cache
        let task = Task<UIImage?, Never> {
            let outcome = await Task.detached(priority: .utility) { () -> (UIImage?, Bool) in
                if Task.isCancelled { return (nil, false) }
                if let diskImage = localCache.loadDiskImage(forKey: key) {
                    return (diskImage, false)
                }
                if Task.isCancelled { return (nil, false) }
                let rendered = Self.renderCuteStickerImage(for: desc)
                localCache.storeMemoryImage(rendered, forKey: key)
                localCache.saveDiskImage(rendered, forKey: key)
                return (rendered, true)
            }.value

            if outcome.0 != nil {
                if outcome.1 {
                    self.renderCountByKey[key, default: 0] += 1
                } else {
                    self.cacheHitCount += 1
                }
            }
            return outcome.0
        }

        inFlightTasks[key] = task
        let image = await task.value
        inFlightTasks[key] = nil
        return image
    }

    /// Trả về `UIImage` minh họa đồng bộ cho một `VocabularyWord`, ưu tiên ảnh người dùng -> RAM cache -> Disk cache -> Render sticker hợp lệ.
    public func illustrationImage(for word: VocabularyWord) -> UIImage? {
        if word.isIllustrationDisabled == true || word.illustrationNeedsReview == true {
            return nil
        }

        // Ưu tiên 1: Ảnh người dùng tự chọn / tải lên (an toàn nếu tệp hỏng - TC12)
        if let filename = word.customIllustrationFilename, !filename.isEmpty {
            let customKey = "custom:\(filename)"
            if let cached = cache.cachedMemoryImage(forKey: customKey) {
                cacheHitCount += 1
                return cached
            }
            let fileURL = customImagesDirectory.appendingPathComponent(filename)
            if let data = try? Data(contentsOf: fileURL), let img = UIImage(data: data) {
                cache.storeMemoryImage(img, forKey: customKey)
                return img
            }
        }

        let desc = descriptor(for: word)
        guard desc.isIllustratable else { return nil }
        return cachedOrRenderedSticker(for: desc)
    }

    public func illustrationImage(forSense sense: SampleVocabularySeeder.WordSenseSuggestion, term: String) -> UIImage? {
        let desc = descriptor(forSense: sense, term: term)
        guard desc.isIllustratable else { return nil }
        return cachedOrRenderedSticker(for: desc)
    }

    private func cachedOrRenderedSticker(for desc: WordIllustrationDescriptor) -> UIImage? {
        let key = desc.senseKey

        // RAM Cache hit
        if let memCached = cache.cachedMemoryImage(forKey: key) {
            cacheHitCount += 1
            return memCached
        }

        // Disk Cache hit
        if let diskImage = cache.loadDiskImage(forKey: key) {
            cacheHitCount += 1
            return diskImage
        }

        // Render sticker pastel dễ thương lần đầu tiên cho nghĩa từ này (không tạo lại ở những lần sau - TC09)
        let rendered = Self.renderCuteStickerImage(for: desc)
        cache.storeMemoryImage(rendered, forKey: key)
        cache.saveDiskImage(rendered, forKey: key)
        renderCountByKey[key, default: 0] += 1
        return rendered
    }

    private nonisolated static func renderCuteStickerImage(for desc: WordIllustrationDescriptor) -> UIImage {
        let size = CGSize(width: 320, height: 320)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let cg = context.cgContext
            let bounds = CGRect(origin: .zero, size: size)
            let pastelColor = uiColor(fromHex: desc.pastelBackgroundHex)
            let accentColor = uiColor(fromHex: desc.accentHex)
            let champagneGold = UIColor(red: 0xFF / 255.0, green: 0xC8 / 255.0, blue: 0x3D / 255.0, alpha: 1.0)

            // 1. Nền gradient 2.5D tươi sáng nhiều chiều sâu
            let topColor = pastelColor.withAlphaComponent(0.95)
            let bottomColor = blend(pastelColor, with: accentColor, factor: 0.16)
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [topColor.cgColor, bottomColor.cgColor] as CFArray,
                locations: [0.0, 1.0]
            ) {
                cg.saveGState()
                UIBezierPath(roundedRect: bounds, cornerRadius: 44).addClip()
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: size.width * 0.2, y: 0),
                    end: CGPoint(x: size.width * 0.8, y: size.height),
                    options: []
                )
                cg.restoreGState()
            } else {
                pastelColor.setFill()
                UIBezierPath(roundedRect: bounds, cornerRadius: 44).fill()
            }

            // 2. Đường chân trời / mặt bàn 2.5D mềm ở phía dưới
            let floorPath = UIBezierPath()
            floorPath.move(to: CGPoint(x: 0, y: size.height * 0.72))
            floorPath.addQuadCurve(
                to: CGPoint(x: size.width, y: size.height * 0.72),
                controlPoint: CGPoint(x: size.width * 0.5, y: size.height * 0.62)
            )
            floorPath.addLine(to: CGPoint(x: size.width, y: size.height))
            floorPath.addLine(to: CGPoint(x: 0, y: size.height))
            floorPath.close()
            blend(pastelColor, with: accentColor, factor: 0.25).withAlphaComponent(0.45).setFill()
            floorPath.fill()

            // 3. Thẻ khối 2.5D bo tròn mềm trung tâm có gờ đáy nổi 3D & vệt bóng góc trên trái
            let stageRect = CGRect(x: 56, y: 50, width: 208, height: 204)
            let stageDepthRect = CGRect(x: 56, y: 60, width: 208, height: 204)
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 8), blur: 14, color: accentColor.withAlphaComponent(0.22).cgColor)
            blend(accentColor, with: .black, factor: 0.18).withAlphaComponent(0.30).setFill()
            UIBezierPath(roundedRect: stageDepthRect, cornerRadius: 56).fill()
            cg.restoreGState()

            UIColor.white.withAlphaComponent(0.96).setFill()
            UIBezierPath(roundedRect: stageRect, cornerRadius: 56).fill()

            accentColor.withAlphaComponent(0.22).setStroke()
            let stageRing = UIBezierPath(roundedRect: stageRect.insetBy(dx: 5, dy: 5), cornerRadius: 51)
            stageRing.lineWidth = 3
            stageRing.stroke()

            cg.saveGState()
            cg.translateBy(x: 98, y: 74)
            cg.rotate(by: -0.35)
            UIColor.white.withAlphaComponent(0.65).setFill()
            UIBezierPath(roundedRect: CGRect(x: -26, y: -5, width: 52, height: 10), cornerRadius: 5).fill()
            cg.restoreGState()

            // 4. Các hạt trang trí lấp lánh nhẹ
            champagneGold.withAlphaComponent(0.82).setFill()
            UIBezierPath(ovalIn: CGRect(x: 34, y: 38, width: 14, height: 14)).fill()
            UIBezierPath(ovalIn: CGRect(x: size.width - 46, y: 44, width: 11, height: 11)).fill()
            accentColor.withAlphaComponent(0.30).setFill()
            UIBezierPath(ovalIn: CGRect(x: 38, y: size.height - 54, width: 12, height: 12)).fill()

            // 5. Biểu tượng chủ thể đa sắc nét
            let paletteConfig = UIImage.SymbolConfiguration(pointSize: 98, weight: .bold)
                .applying(UIImage.SymbolConfiguration(paletteColors: [accentColor, blend(accentColor, with: champagneGold, factor: 0.35)]))
            let monoConfig = UIImage.SymbolConfiguration(pointSize: 98, weight: .bold)
            if let primaryIcon = UIImage(systemName: desc.primarySymbol, withConfiguration: paletteConfig)
                ?? UIImage(systemName: desc.primarySymbol, withConfiguration: monoConfig)?
                    .withTintColor(accentColor, renderingMode: .alwaysOriginal) {
                let iconSize = primaryIcon.size
                let origin = CGPoint(
                    x: (size.width - iconSize.width) / 2,
                    y: stageRect.midY - iconSize.height / 2
                )
                primaryIcon.draw(at: origin)
            } else {
                let emojiStr = desc.badgeEmoji as NSString
                let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 92)]
                let emojiSize = emojiStr.size(withAttributes: attrs)
                emojiStr.draw(
                    at: CGPoint(x: (size.width - emojiSize.width) / 2, y: stageRect.midY - emojiSize.height / 2),
                    withAttributes: attrs
                )
            }

            // 6. Huy hiệu phụ góc phải dưới kiểu khối nút 2.5D đồng bộ
            if let secondary = desc.secondarySymbol,
               let secIcon = UIImage(
                   systemName: secondary,
                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .bold)
               )?.withTintColor(accentColor, renderingMode: .alwaysOriginal) {
                let badgeCircle = CGRect(x: size.width - 96, y: size.height - 100, width: 64, height: 64)
                let badgeDepth = CGRect(x: size.width - 96, y: size.height - 94, width: 64, height: 64)
                cg.saveGState()
                cg.setShadow(offset: CGSize(width: 0, height: 4), blur: 8, color: UIColor.black.withAlphaComponent(0.12).cgColor)
                blend(accentColor, with: .black, factor: 0.16).withAlphaComponent(0.36).setFill()
                UIBezierPath(roundedRect: badgeDepth, cornerRadius: 22).fill()
                cg.restoreGState()

                UIColor.white.setFill()
                UIBezierPath(roundedRect: badgeCircle, cornerRadius: 22).fill()

                accentColor.withAlphaComponent(0.32).setStroke()
                let ring = UIBezierPath(roundedRect: badgeCircle, cornerRadius: 22)
                ring.lineWidth = 2.5
                ring.stroke()

                let secOrigin = CGPoint(
                    x: badgeCircle.midX - secIcon.size.width / 2,
                    y: badgeCircle.midY - secIcon.size.height / 2
                )
                secIcon.draw(at: secOrigin)
            }
        }
    }

    private nonisolated static func blend(_ c1: UIColor, with c2: UIColor, factor: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        c1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        c2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let f = max(0, min(1, factor))
        return UIColor(
            red: r1 * (1 - f) + r2 * f,
            green: g1 * (1 - f) + g2 * f,
            blue: b1 * (1 - f) + b2 * f,
            alpha: a1 * (1 - f) + a2 * f
        )
    }

    /// Chủ đề minh họa 2.5D dự phòng dành riêng cho thẻ minh họa vuông (kể cả từ trừu tượng vẫn có thẻ màu + biểu tượng đẹp, bấm vào phát âm được).
    public func visualFallbackTheme(for word: VocabularyWord) -> (symbol: String, secondarySymbol: String, topHex: UInt32, bottomHex: UInt32, accentHex: UInt32) {
        let posLow = word.partOfSpeech.lowercased()
        let topicIcon = word.topics.first?.iconName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedSymbol: String
        if !topicIcon.isEmpty {
            resolvedSymbol = topicIcon
        } else if posLow.contains("verb") || posLow.contains("động từ") {
            resolvedSymbol = "bolt.circle.fill"
        } else if posLow.contains("adj") || posLow.contains("tính từ") {
            resolvedSymbol = "sparkles"
        } else if posLow.contains("adv") || posLow.contains("trạng từ") {
            resolvedSymbol = "wind"
        } else {
            resolvedSymbol = "text.book.closed.fill"
        }

        if let hexStr = word.topics.first?.colorHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted),
           let accent = UInt32(hexStr, radix: 16), accent > 0 {
            return (resolvedSymbol, "waveform.circle.fill", 0xEAF2FF, 0xDCEBFF, accent)
        }
        return (resolvedSymbol, "waveform.circle.fill", 0xEAF2FF, 0xDCEBFF, 0x1D6BFF)
    }

    private nonisolated static func uiColor(fromHex hex: UInt32) -> UIColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }

    // MARK: - 3. User Custom Image, Invalidation & Cleanup (§4.1 & §4.2, TC11 & TC12)

    /// Lưu ảnh do người dùng tự chọn từ Photos làm hình minh họa riêng cho nghĩa hiện tại của từ.
    /// Tự động downsample về tối đa 640px qua ImageIO để tránh ngốn RAM khi hiển thị hoặc cache nhiều thẻ từ vựng.
    @discardableResult
    public func saveCustomIllustrationData(_ data: Data, for word: VocabularyWord) -> Bool {
        let sampledImage: UIImage?
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           CGImageSourceGetCount(source) > 0 {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 640
            ]
            if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                sampledImage = UIImage(cgImage: cgImage)
            } else {
                sampledImage = UIImage(data: data)
            }
        } else {
            sampledImage = UIImage(data: data)
        }

        guard let image = sampledImage, let jpegOrPng = image.jpegData(compressionQuality: 0.84) else {
            return false
        }
        let filename = "\(word.id.uuidString)_\(UUID().uuidString.prefix(8)).jpg"
        let destination = customImagesDirectory.appendingPathComponent(filename)
        do {
            try jpegOrPng.write(to: destination, options: .atomic)
            if let oldCustom = word.customIllustrationFilename, !oldCustom.isEmpty {
                let oldURL = customImagesDirectory.appendingPathComponent(oldCustom)
                try? fileManager.removeItem(at: oldURL)
                cache.removeMemoryImage(forKey: "custom:\(oldCustom)")
            }
            word.customIllustrationFilename = filename
            word.illustrationSenseKey = word.effectiveSenseKey
            word.isIllustrationDisabled = false
            word.illustrationNeedsReview = false
            cache.storeMemoryImage(image, forKey: "custom:\(filename)")
            objectWillChange.send()
            return true
        } catch {
            return false
        }
    }

    /// Khôi phục minh họa mặc định cho đúng nghĩa hiện tại (ví dụ sau khi đổi nghĩa và xác nhận lại)
    public func resetToDefaultIllustration(for word: VocabularyWord) {
        if let oldCustom = word.customIllustrationFilename, !oldCustom.isEmpty {
            let oldURL = customImagesDirectory.appendingPathComponent(oldCustom)
            try? fileManager.removeItem(at: oldURL)
            cache.removeMemoryImage(forKey: "custom:\(oldCustom)")
        }
        word.customIllustrationFilename = nil
        word.isIllustrationDisabled = false
        word.illustrationNeedsReview = false
        word.illustrationSenseKey = word.effectiveSenseKey
        objectWillChange.send()
    }

    /// Ẩn minh họa cho từ cụ thể nếu người dùng không muốn dùng hình
    public func disableIllustration(for word: VocabularyWord) {
        word.isIllustrationDisabled = true
        objectWillChange.send()
    }

    /// Kiểm tra O(1) xem từ hiện tại có đủ điều kiện hiển thị thẻ minh họa hay không mà không nạp/render ảnh trên main thread.
    public func shouldShowIllustrationCard(for word: VocabularyWord) -> Bool {
        if word.isIllustrationDisabled == true {
            return false
        }
        if word.illustrationNeedsReview == true {
            return true
        }
        if let custom = word.customIllustrationFilename, !custom.isEmpty {
            return true
        }
        return descriptor(for: word).isIllustratable
    }

    /// Kiểm tra thực sự có ảnh minh họa hợp nghĩa & tải được (không dùng icon Collection làm ảnh từ).
    /// Trả về `false` khi từ bị ẩn ảnh, cần chọn lại ảnh, không có ảnh phù hợp, hoặc ảnh tùy chỉnh bị thiếu/hỏng.
    public func hasDisplayableIllustration(for word: VocabularyWord) -> Bool {
        if word.isIllustrationDisabled == true || word.illustrationNeedsReview == true {
            return false
        }
        if let custom = word.customIllustrationFilename, !custom.isEmpty {
            let customKey = "custom:\(custom)"
            if cache.cachedMemoryImage(forKey: customKey) != nil {
                return true
            }
            let fileURL = customImagesDirectory.appendingPathComponent(custom)
            if let data = try? Data(contentsOf: fileURL), UIImage(data: data) != nil {
                return true
            }
            // Ảnh tùy chỉnh bị thiếu hoặc tải lỗi -> ẩn khung ảnh ngay, không dựng khung rỗng
            return false
        }
        return descriptor(for: word).isIllustratable
    }

    /// Dọn dẹp các file cache không còn được tham chiếu để tránh phình dung lượng (§4.2)
    public func cleanupUnusedCacheFiles(retainingSenseKeys: Set<String>) {
        cache.cleanupUnusedCacheFiles(retainingSenseKeys: retainingSenseKeys)
    }

    /// Tính tổng dung lượng cache hình minh họa tự sinh trên ổ đĩa (không chạm ảnh tùy chỉnh của người dùng).
    public func diskCacheSizeBytes() -> Int64 {
        cache.diskCacheSizeBytes()
    }

    /// Giới hạn dung lượng ổ đĩa cho cache minh họa tự sinh, giữ nguyên 100% ảnh do người dùng chọn.
    @discardableResult
    public func enforceDiskCacheLimit(maxBytes: Int64 = VocabularyIllustrationCache.defaultDiskLimitBytes) -> Int {
        cache.enforceDiskCacheLimit(maxBytes: maxBytes)
    }

    public nonisolated static func formatDiskCacheSize(bytes: Int64) -> String {
        if bytes <= 0 { return "0 KB" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    public func formattedDiskCacheSize() -> String {
        Self.formatDiskCacheSize(bytes: diskCacheSizeBytes())
    }

    public func formattedDiskCacheSizeAsync() async -> String {
        let cacheRef = cache
        return await Task.detached(priority: .utility) {
            Self.formatDiskCacheSize(bytes: cacheRef.diskCacheSizeBytes())
        }.value
    }

    /// Xóa toàn bộ cache minh họa tự sinh (RAM + disk), vẫn giữ nguyên ảnh tùy chỉnh do người dùng upload.
    public func clearGeneratedIllustrationCache() {
        inFlightTasks.values.forEach { $0.cancel() }
        inFlightTasks.removeAll()
        cache.clearGeneratedDiskCache()
        objectWillChange.send()
    }

    public func clearMemoryCacheForTesting() {
        cache.clearMemory()
    }
    #endif
}

// MARK: - Cute Premium Scrollingo Illustration Card Component (On-Demand Async, Zero Main-Thread Block — V26.2 §4.3)
public struct VocabularyIllustrationCardView: View {
    public let word: VocabularyWord
    public let height: CGFloat
    public let showFallbackBadge: Bool
    #if canImport(UIKit)
    public let preloadedImage: UIImage?
    #endif
    public var onTap: (() -> Void)?

    @ObservedObject private var illustrationService = VocabularyIllustrationService.shared
    #if canImport(UIKit)
    @State private var asyncImage: UIImage?
    @State private var loadedSenseKey: String = ""
    @State private var isLoading: Bool = false

    public init(
        word: VocabularyWord,
        height: CGFloat = 160,
        showFallbackBadge: Bool = true,
        preloadedImage: UIImage? = nil,
        onTap: (() -> Void)? = nil
    ) {
        self.word = word
        self.height = height
        self.showFallbackBadge = showFallbackBadge
        self.preloadedImage = preloadedImage
        self.onTap = onTap
    }
    #else
    public init(
        word: VocabularyWord,
        height: CGFloat = 160,
        showFallbackBadge: Bool = true,
        onTap: (() -> Void)? = nil
    ) {
        self.word = word
        self.height = height
        self.showFallbackBadge = showFallbackBadge
        self.onTap = onTap
    }
    #endif

    private var taskIdentity: String {
        "\(word.id.uuidString)|\(word.effectiveSenseKey)|\(word.customIllustrationFilename ?? "")|\(word.isIllustrationDisabled ?? false)|\(word.illustrationNeedsReview ?? false)"
    }

    public var body: some View {
        let desc = illustrationService.descriptor(for: word)
        #if canImport(UIKit)
        let activeImage: UIImage? = {
            if word.isIllustrationDisabled == true || word.illustrationNeedsReview == true {
                return nil
            }
            if let preloadedImage {
                return preloadedImage
            }
            if loadedSenseKey == taskIdentity, let asyncImage {
                return asyncImage
            }
            return illustrationService.cachedMemoryImageIfAvailable(for: word)
        }()

        Group {
            if let uiImage = activeImage {
                let cardContent = ZStack(alignment: .bottomTrailing) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background(Color(hex: desc.pastelBackgroundHex).opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(Color(hex: desc.accentHex).opacity(0.26), lineWidth: 1.5)
                        )

                    if onTap != nil {
                        ScrollingoSpeakerIcon(
                            isSpeaking: false,
                            size: 15,
                            primaryColor: Color(hex: 0x0EA5E9)
                        )
                        .frame(width: 30, height: 30)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                        .padding(10)
                    } else if !desc.badgeEmoji.isEmpty && word.customIllustrationFilename == nil {
                        Text(desc.badgeEmoji)
                            .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .callout))
                            .padding(6)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                            .padding(10)
                    }
                }

                if let onTap {
                    Button {
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                        onTap()
                    } label: {
                        cardContent
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hình minh họa từ \(word.word). Nhấn để nghe phát âm.")
                } else {
                    cardContent
                        .accessibilityLabel("Hình minh họa Scrollingo cho từ \(word.word): \(word.vietnameseMeaning)")
                }
            } else if showFallbackBadge {
                fallbackCard(descriptor: desc)
            } else if isLoading && illustrationService.hasDisplayableIllustration(for: word) {
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color(hex: desc.pastelBackgroundHex).opacity(0.45))
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                    ProgressView()
                        .tint(Color(hex: desc.accentHex))
                }
            }
        }
        .task(id: taskIdentity) {
            if preloadedImage != nil || illustrationService.cachedMemoryImageIfAvailable(for: word) != nil {
                return
            }
            guard illustrationService.hasDisplayableIllustration(for: word) else {
                asyncImage = nil
                loadedSenseKey = taskIdentity
                isLoading = false
                return
            }
            isLoading = true
            let result = await illustrationService.loadIllustrationAsync(for: word)
            if !Task.isCancelled {
                asyncImage = result
                loadedSenseKey = taskIdentity
                isLoading = false
            }
        }
        #else
        if showFallbackBadge {
            fallbackCard(descriptor: desc)
        }
        #endif
    }

    private func fallbackCard(descriptor desc: WordIllustrationDescriptor) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.Colors.champagneGold.opacity(0.18))
                    .frame(width: 46, height: 46)
                ScrollingoInlineIcon(
                    word.illustrationNeedsReview == true ? "arrow.triangle.2.circlepath" : "text.book.closed.fill",
                    size: 20,
                    color: Theme.Colors.champagneGold
                )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(word.illustrationNeedsReview == true ? "Nghĩa vừa thay đổi — cần chọn lại hình" : "Ghi nhớ theo ngữ cảnh & ví dụ")
                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Text("Nghe phát âm và đọc câu ví dụ để liên kết nghĩa \"\(word.vietnameseMeaning)\"")
                    .font(Theme.Typography.tiny)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
        .accessibilityLabel("Thẻ học từ \(word.word) trong Scrollingo")
    }
}

// MARK: - V39.0 Interactive Tap-to-Pronounce Square 2.5D Illustration Tile
/// Ô ảnh minh họa vuông bo góc 2.5D đặt cạnh từ mục tiêu — bấm trực tiếp vào ảnh để phát âm ngay kèm phản hồi nảy & rung nhẹ.
public struct WordInteractiveIllustrationTile: View {
    public let word: VocabularyWord
    public var size: CGFloat = 108
    #if canImport(UIKit)
    public var preloadedImage: UIImage? = nil
    #endif
    public let onTapPronounce: () -> Void

    @ObservedObject private var illustrationService = VocabularyIllustrationService.shared
    #if canImport(UIKit)
    @State private var asyncImage: UIImage? = nil
    @State private var loadedKey: String = ""
    #endif
    @State private var isPressedBounce: Bool = false
    @State private var isSpeakingHighlight: Bool = false

    #if canImport(UIKit)
    public init(
        word: VocabularyWord,
        size: CGFloat = 108,
        preloadedImage: UIImage? = nil,
        onTapPronounce: @escaping () -> Void
    ) {
        self.word = word
        self.size = size
        self.preloadedImage = preloadedImage
        self.onTapPronounce = onTapPronounce
    }
    #else
    public init(
        word: VocabularyWord,
        size: CGFloat = 108,
        onTapPronounce: @escaping () -> Void
    ) {
        self.word = word
        self.size = size
        self.onTapPronounce = onTapPronounce
    }
    #endif

    private var taskIdentity: String {
        "\(word.id.uuidString)|\(word.effectiveSenseKey)|\(word.customIllustrationFilename ?? "")|\(word.isIllustrationDisabled ?? false)"
    }

    public var body: some View {
        let desc = illustrationService.descriptor(for: word)
        #if canImport(UIKit)
        let activeImage: UIImage? = {
            if word.isIllustrationDisabled == true || word.illustrationNeedsReview == true {
                return nil
            }
            if let preloadedImage {
                return preloadedImage
            }
            if loadedKey == taskIdentity, let asyncImage {
                return asyncImage
            }
            return illustrationService.cachedMemoryImageIfAvailable(for: word)
        }()

        Group {
            if let uiImage = activeImage {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.55)) {
                        isPressedBounce = true
                        isSpeakingHighlight = true
                    }
                    onTapPronounce()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.65)) {
                            isPressedBounce = false
                        }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.68) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            isSpeakingHighlight = false
                        }
                    }
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size, height: size)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(
                                        isSpeakingHighlight
                                            ? Color(hex: 0x0EA5E9)
                                            : Color(hex: desc.accentHex).opacity(0.28),
                                        lineWidth: isSpeakingHighlight ? 2.5 : 1.5
                                    )
                            )

                        ScrollingoSpeakerIcon(
                            isSpeaking: isSpeakingHighlight,
                            size: 13,
                            primaryColor: isSpeakingHighlight ? .white : Color(hex: 0x0284C7)
                        )
                        .frame(width: 24, height: 24)
                        .background(isSpeakingHighlight ? Color(hex: 0x0EA5E9) : Color.white.opacity(0.92))
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.12), radius: 3, y: 1.5)
                        .padding(6)
                    }
                    .scaleEffect(isPressedBounce ? 0.93 : 1.0)
                    .shadow(color: Color.black.opacity(0.08), radius: 8, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ảnh minh họa từ \(word.word). Nhấn để nghe phát âm.")
                .accessibilityIdentifier("word_illustration_pronounce_button")
            }
        }
        .task(id: taskIdentity) {
            if preloadedImage != nil || illustrationService.cachedMemoryImageIfAvailable(for: word) != nil {
                return
            }
            guard illustrationService.hasDisplayableIllustration(for: word) else {
                asyncImage = nil
                loadedKey = taskIdentity
                return
            }
            let rendered = await illustrationService.loadIllustrationAsync(for: word)
            if !Task.isCancelled {
                asyncImage = rendered
                loadedKey = taskIdentity
            }
        }
        #else
        EmptyView()
        #endif
    }
}
