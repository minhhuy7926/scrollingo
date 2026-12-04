import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

/// Loại nguồn của Bộ từ (Collection) (V15.0 §4.2 & §8)
public enum CollectionSourceType: String, Codable, CaseIterable, Sendable {
    case builtIn = "builtIn"
    case userCreated = "userCreated"
}

/// Typealias chuẩn cho Collection (V15.0 §8) — đồng nhất với VocabularyTopic hiện có để bảo toàn 100% dữ liệu & quan hệ SwiftData
public typealias VocabularyCollection = VocabularyTopic

@Model
public final class VocabularyTopic {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var iconName: String
    public var colorHex: String
    public var isDefault: Bool
    public var createdAt: Date

    // V15.0 / V18.0 Collection Management Fields (Optional for lightweight SwiftData migration)
    public var isEnabled: Bool?
    public var isInMyLibrary: Bool?
    public var sourceTypeRaw: String?
    public var summaryText: String?
    public var cefrLevelTag: String?
    public var sortOrder: Int?

    // V23.0 / V24.1 ForumFlash Provenance Fields (Optional for lightweight SwiftData migration)
    public var collectionStableID: String?
    public var vietnameseTitle: String?
    public var originalTopicName: String?
    public var sourceName: String?
    public var sourceFile: String?
    public var sourceVersion: String?
    public var catalogWordCount: Int?
    public var illustrationAssetName: String?

    // V25.0 Cached Summary Counts (Optional for lightweight SwiftData migration; avoids faulting 5,000+ words on Home/TabView)
    public var cachedTotalWordsCount: Int?
    public var cachedLearnedWordsCount: Int?
    public var cachedNewWordsCount: Int?
    public var cachedFamiliarWordsCount: Int?
    public var cachedSolidWordsCount: Int?
    public var cachedMasteredWordsCount: Int?
    public var cachedCEFRCountsRaw: String?
    public var summaryUpdatedAt: Date?

    @Relationship(inverse: \VocabularyWord.topics)
    public var words: [VocabularyWord]

    public init(
        id: UUID = UUID(),
        name: String,
        iconName: String = "folder.fill",
        colorHex: String = "EC4899",
        isDefault: Bool = false,
        isEnabled: Bool? = true,
        isInMyLibrary: Bool? = true,
        sourceTypeRaw: String? = nil,
        summaryText: String? = nil,
        cefrLevelTag: String? = nil,
        sortOrder: Int? = nil,
        collectionStableID: String? = nil,
        vietnameseTitle: String? = nil,
        originalTopicName: String? = nil,
        sourceName: String? = nil,
        sourceFile: String? = nil,
        sourceVersion: String? = nil,
        catalogWordCount: Int? = nil,
        illustrationAssetName: String? = nil,
        cachedTotalWordsCount: Int? = nil,
        cachedLearnedWordsCount: Int? = nil,
        cachedNewWordsCount: Int? = nil,
        cachedFamiliarWordsCount: Int? = nil,
        cachedSolidWordsCount: Int? = nil,
        cachedMasteredWordsCount: Int? = nil,
        cachedCEFRCountsRaw: String? = nil,
        summaryUpdatedAt: Date? = nil,
        createdAt: Date = Date(),
        words: [VocabularyWord] = []
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.isDefault = isDefault
        self.isEnabled = isEnabled ?? true
        self.isInMyLibrary = isInMyLibrary ?? true
        self.sourceTypeRaw = sourceTypeRaw ?? (isDefault ? CollectionSourceType.builtIn.rawValue : CollectionSourceType.userCreated.rawValue)
        self.summaryText = summaryText
        self.cefrLevelTag = cefrLevelTag
        self.sortOrder = sortOrder
        self.collectionStableID = collectionStableID
        self.vietnameseTitle = vietnameseTitle
        self.originalTopicName = originalTopicName
        self.sourceName = sourceName
        self.sourceFile = sourceFile
        self.sourceVersion = sourceVersion
        self.catalogWordCount = catalogWordCount
        self.illustrationAssetName = illustrationAssetName
        self.cachedTotalWordsCount = cachedTotalWordsCount
        self.cachedLearnedWordsCount = cachedLearnedWordsCount
        self.cachedNewWordsCount = cachedNewWordsCount
        self.cachedFamiliarWordsCount = cachedFamiliarWordsCount
        self.cachedSolidWordsCount = cachedSolidWordsCount
        self.cachedMasteredWordsCount = cachedMasteredWordsCount
        self.cachedCEFRCountsRaw = cachedCEFRCountsRaw
        self.summaryUpdatedAt = summaryUpdatedAt
        self.createdAt = createdAt
        self.words = words
    }
}

// MARK: - Collection Computed Properties & Progress Helpers (V15.0 §3.3, §3.4, §4)
public extension VocabularyTopic {
    /// Tiêu đề hiển thị tiếng Việt thân thiện cho các bộ từ mặc định hoặc tên tự đặt
    var displayTitle: String {
        if let vn = vietnameseTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !vn.isEmpty {
            return vn
        }
        switch name {
        case "Daily Life": return "Cuộc sống hằng ngày"
        case "Work": return "Công việc"
        case "Technology": return "Công nghệ thông tin"
        case "Education": return "Giáo dục & Học thuật"
        case "Health": return "Sức khỏe"
        case "Travel": return "Du lịch"
        case "Communication": return "Tiếng Anh giao tiếp"
        case "Business": return "Tiếng Anh thương mại"
        case "Architecture": return "Nội thất"
        case "IELTS / TOEIC": return "IELTS & TOEIC"
        case "Cities & Urban Life": return "Thành phố & Đời sống đô thị"
        case "Crime & Justice": return "Tội phạm & Pháp luật"
        case "Culture & Heritage": return "Văn hóa & Di sản"
        case "Economy & Consumerism": return "Kinh tế & Tiêu dùng"
        case "Education & Learning": return "Giáo dục & Học tập"
        case "Energy & Resources": return "Năng lượng & Tài nguyên"
        case "Environment & Climate": return "Môi trường & Khí hậu"
        case "Equality & Social Change": return "Bình đẳng & Biến đổi xã hội"
        case "Family & Children": return "Gia đình & Trẻ em"
        case "Food & Agriculture": return "Thực phẩm & Nông nghiệp"
        case "Globalisation & Trade": return "Toàn cầu hóa & Thương mại"
        case "Government & Policy": return "Chính phủ & Chính sách"
        case "Health & Well-being": return "Sức khỏe & Đời sống"
        case "Housing & Communities": return "Nhà ở & Cộng đồng"
        case "Language & Communication": return "Ngôn ngữ & Giao tiếp"
        case "Media & Advertising": return "Truyền thông & Quảng cáo"
        case "Oceans & Water": return "Đại dương & Nguồn nước"
        case "Personal Finance & Household Life": return "Tài chính cá nhân & Đời sống gia đình"
        case "Population & Migration": return "Dân số & Di cư"
        case "Science & Research": return "Khoa học & Nghiên cứu"
        case "Sport & Active Lifestyles": return "Thể thao & Lối sống năng động"
        case "Technology & Digital Life": return "Công nghệ & Đời sống số"
        case "Tourism & Travel": return "Du lịch & Lữ hành"
        case "Transport & Mobility": return "Giao thông & Di chuyển"
        case "Work & Employment": return "Công việc & Việc làm"
        default: return name
        }
    }

    var isForumFlashCollection: Bool {
        sourceName == "ForumFlash"
    }

    var effectiveOriginalTopicName: String {
        if let original = originalTopicName, !original.isEmpty {
            return original
        }
        return name
    }

    var effectiveSortOrder: Int {
        sortOrder ?? Int.max
    }

    var collectionSubtitle: String {
        if let summary = summaryText, !summary.isEmpty {
            return summary
        }
        switch name {
        case "Daily Life": return "Từ vựng sinh hoạt, đồ vật và thói quen thường nhật."
        case "Work": return "Từ vựng môi trường công sở, hiệu suất và sự nghiệp."
        case "Technology": return "Thuật ngữ máy tính, phần mềm và công nghệ số."
        case "Education": return "Từ vựng trường lớp, nghiên cứu và phương pháp học."
        case "Health": return "Chăm sóc sức khỏe, y tế và lối sống lành mạnh."
        case "Travel": return "Hành trình, phương tiện di chuyển và khám phá văn hóa."
        case "Communication": return "Giao tiếp tự nhiên, hội thoại và kết nối xã hội."
        case "Business": return "Thương mại, đàm phán, quản trị và chiến lược."
        case "Architecture": return "Nội thất, không gian sống, tòa nhà và thiết kế."
        case "IELTS / TOEIC": return "Từ vựng học thuật và giao tiếp quốc tế cốt lõi."
        default: return isBuiltIn ? "Bộ từ vựng chọn lọc của Scrollingo." : "Bộ từ vựng cá nhân do bạn tự tạo."
        }
    }

    var isBuiltIn: Bool {
        if let raw = sourceTypeRaw {
            return raw == CollectionSourceType.builtIn.rawValue
        }
        return isDefault
    }

    /// Bộ từ đã được thêm vào "Bộ từ của tôi" (My Collections) hay đang ở mục "Khám phá" (Explore)
    var isAddedToLibrary: Bool {
        get { isInMyLibrary ?? true }
        set { isInMyLibrary = newValue }
    }

    /// Trạng thái bật/tắt đưa vào nguồn chọn từ học hằng ngày (§4.1)
    var isEnabledForStudy: Bool {
        get { isEnabled ?? true }
        set { isEnabled = newValue }
    }

    /// Tổng số từ trong bộ
    var totalWordsCount: Int {
        words.count
    }

    /// Số từ theo từng cấp độ trong 4 cấp độ ghi nhớ chuẩn (V18.0 & V19.0)
    func wordCount(for level: WordMemoryLevel) -> Int {
        words.filter { $0.memoryLevel == level }.count
    }

    /// Số từ đã đạt tối thiểu Familiar trở lên (Familiar, Solid hoặc Mastered)
    var learnedWordsCount: Int {
        words.filter { $0.isLearned }.count
    }

    /// Số từ đang làm quen hoặc luyện tập chưa đạt Familiar
    var inProgressWordsCount: Int {
        words.filter { !$0.isLearned && ($0.hasPracticed || $0.familiarizationState != .unseen) }.count
    }

    /// Số từ đã thành thạo lâu dài (Mastered)
    var masteredWordsCount: Int {
        words.filter { $0.memoryLevel == .mastered }.count
    }

    /// Tỷ lệ hoàn thành (0.0 ... 1.0)
    var progressFraction: Double {
        guard !words.isEmpty else { return 0.0 }
        return Double(learnedWordsCount) / Double(words.count)
    }

    static let cefrSummarySchemaPrefix = "v2|"

    var hasCurrentCEFRSummaryCache: Bool {
        (cachedCEFRCountsRaw ?? "").hasPrefix(Self.cefrSummarySchemaPrefix)
    }

    /// Phân bố CEFR tổng thể của bộ từ được cache sẵn trong O(1).
    var cachedCEFRTotals: [CEFRLevel: Int] {
        guard var raw = cachedCEFRCountsRaw, !raw.isEmpty else { return [:] }
        if raw.hasPrefix(Self.cefrSummarySchemaPrefix) {
            raw = String(raw.dropFirst(Self.cefrSummarySchemaPrefix.count))
        }
        var map: [CEFRLevel: Int] = [:]
        for pair in raw.split(separator: ",") {
            let parts = pair.split(separator: ":", maxSplits: 1)
            guard parts.count == 2,
                  let level = CEFRLevel.parseStrict(String(parts[0])),
                  let count = Int(parts[1]) else { continue }
            map[level] = count
        }
        return map
    }

    /// Số chặng học thực tế khi tách theo CEFR `A1–C2` (khớp với `CollectionDetailView`).
    var fastStudyLevelsCount: Int {
        CollectionLevelPartitioner.unitCount(
            forCEFRTotals: cachedCEFRTotals,
            fallbackWordCount: fastTotalWordsCount
        )
    }

    /// Cập nhật bản tóm tắt đếm từ đã cache để render Home/Catalog/Settings trong O(1) không fault 5.000+ từ.
    func recalculateCachedSummary(now: Date = Date()) {
        var seenIDs = Set<UUID>()
        var total = 0
        var learned = 0
        var newCount = 0
        var familiarCount = 0
        var solidCount = 0
        var masteredCount = 0
        var cefrTally: [CEFRLevel: Int] = [:]

        for word in words where seenIDs.insert(word.id).inserted {
            total += 1
            if word.isLearned {
                learned += 1
            }
            switch word.memoryLevel {
            case .newWord:
                newCount += 1
            case .familiar:
                familiarCount += 1
            case .solid:
                solidCount += 1
            case .mastered:
                masteredCount += 1
            }
            let effectiveCEFR = CEFRLevelClassifier.effectiveCEFRLevel(for: word)
            cefrTally[effectiveCEFR, default: 0] += 1
        }

        cachedTotalWordsCount = total
        cachedLearnedWordsCount = learned
        cachedNewWordsCount = newCount
        cachedFamiliarWordsCount = familiarCount
        cachedSolidWordsCount = solidCount
        cachedMasteredWordsCount = masteredCount
        let body = CEFRLevel.allCases
            .map { "\($0.code):\(cefrTally[$0] ?? 0)" }
            .joined(separator: ",")
        cachedCEFRCountsRaw = Self.cefrSummarySchemaPrefix + body
        summaryUpdatedAt = now
    }

    var fastTotalWordsCount: Int {
        cachedTotalWordsCount ?? catalogWordCount ?? words.count
    }

    var fastLearnedWordsCount: Int {
        if let cached = cachedLearnedWordsCount {
            return cached
        }
        if (catalogWordCount ?? 0) >= 50 {
            return 0
        }
        return learnedWordsCount
    }

    func fastWordCount(for level: WordMemoryLevel) -> Int {
        switch level {
        case .newWord:
            if let cached = cachedNewWordsCount { return cached }
        case .familiar:
            if let cached = cachedFamiliarWordsCount { return cached }
        case .solid:
            if let cached = cachedSolidWordsCount { return cached }
        case .mastered:
            if let cached = cachedMasteredWordsCount { return cached }
        }
        if (catalogWordCount ?? 0) >= 50 {
            return 0
        }
        return wordCount(for: level)
    }

    var fastProgressFraction: Double {
        let total = fastTotalWordsCount
        guard total > 0 else { return 0.0 }
        return Double(fastLearnedWordsCount) / Double(total)
    }

    /// Đường dẫn tên asset sticker tĩnh trong `Assets.xcassets/CollectionStickers` (V26.2 §2).
    /// Chỉ trả về tên asset khi `UIImage(named:)` thực sự tồn tại trong bundle; nếu là Collection tự tạo không có asset, trả về `nil` để dùng fallback SF Symbol.
    var resolvedIllustrationAssetName: String? {
        let candidate: String?
        if let explicit = illustrationAssetName?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            candidate = explicit
        } else if let stable = collectionStableID?.trimmingCharacters(in: .whitespacesAndNewlines),
                  stable.hasPrefix("forumflash:") {
            let rawID = String(stable.dropFirst("forumflash:".count))
            candidate = Self.mappedStickerAssetName(forRawKey: rawID)
        } else if let file = sourceFile?.trimmingCharacters(in: .whitespacesAndNewlines),
                  file.hasPrefix("forumflash-"),
                  file.hasSuffix(".csv") {
            let rawID = String(file.dropFirst("forumflash-".count).dropLast(".csv".count))
            candidate = Self.mappedStickerAssetName(forRawKey: rawID)
        } else if isBuiltIn {
            let lookupName = (originalTopicName?.isEmpty == false ? originalTopicName! : name)
            candidate = Self.mappedBuiltInStickerAssetName(forTopicName: lookupName)
        } else {
            candidate = nil
        }

        guard let assetName = candidate, !assetName.isEmpty else { return nil }
        #if canImport(UIKit)
        if UIImage(named: assetName, in: Bundle.main, compatibleWith: nil) != nil
            || UIImage(named: assetName) != nil
            || UIImage(named: assetName, in: Bundle(for: VocabularyTopic.self), compatibleWith: nil) != nil {
            return assetName
        }
        return nil
        #else
        return assetName
        #endif
    }

    private static func mappedStickerAssetName(forRawKey rawID: String) -> String {
        switch rawID {
        case "housing-cities":
            return "collection_sticker_housing-communities"
        case "personal-life":
            return "collection_sticker_personal-finance-household-life"
        default:
            return "collection_sticker_\(rawID)"
        }
    }

    private static func mappedBuiltInStickerAssetName(forTopicName name: String) -> String? {
        switch name.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "Cities & Urban Life", "Architecture":
            return "collection_sticker_cities-urban-life"
        case "Crime & Justice":
            return "collection_sticker_crime-justice"
        case "Culture & Heritage":
            return "collection_sticker_culture-heritage"
        case "Economy & Consumerism", "Business":
            return "collection_sticker_economy-consumerism"
        case "Education & Learning", "Education", "IELTS / TOEIC", "IELTS", "TOEIC":
            return "collection_sticker_education-learning"
        case "Energy & Resources":
            return "collection_sticker_energy-resources"
        case "Environment & Climate":
            return "collection_sticker_environment-climate"
        case "Equality & Social Change":
            return "collection_sticker_equality-social-change"
        case "Family & Children":
            return "collection_sticker_family-children"
        case "Food & Agriculture":
            return "collection_sticker_food-agriculture"
        case "Globalisation & Trade":
            return "collection_sticker_globalisation-trade"
        case "Government & Policy":
            return "collection_sticker_government-policy"
        case "Health & Well-being", "Health":
            return "collection_sticker_health-well-being"
        case "Housing & Communities", "Housing & Cities":
            return "collection_sticker_housing-communities"
        case "Language & Communication", "Communication":
            return "collection_sticker_language-communication"
        case "Media & Advertising":
            return "collection_sticker_media-advertising"
        case "Oceans & Water":
            return "collection_sticker_oceans-water"
        case "Personal Finance & Household Life", "Personal Life", "Daily Life":
            return "collection_sticker_personal-finance-household-life"
        case "Population & Migration":
            return "collection_sticker_population-migration"
        case "Science & Research":
            return "collection_sticker_science-research"
        case "Sport & Active Lifestyles":
            return "collection_sticker_sport-active-lifestyles"
        case "Technology & Digital Life", "Technology":
            return "collection_sticker_technology-digital-life"
        case "Tourism & Travel", "Travel":
            return "collection_sticker_tourism-travel"
        case "Transport & Mobility":
            return "collection_sticker_transport-mobility"
        case "Work & Employment", "Work":
            return "collection_sticker_work-employment"
        default:
            return nil
        }
    }
}
