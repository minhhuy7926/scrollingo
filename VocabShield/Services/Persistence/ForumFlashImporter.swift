import Foundation
import SwiftData

/// Đặc tả một Bộ từ ForumFlash chính thức trong Scrollingo (V24.1 & V24.2)
public struct ForumFlashCollectionSpec: Sendable, Identifiable, Equatable {
    public let id: String
    public let filename: String
    public let originalTopic: String
    public let vietnameseTitle: String
    public let summary: String
    public let iconName: String
    public let colorHex: String
    public let expectedRowCount: Int

    public var stableCollectionID: String {
        "forumflash:\(id)"
    }

    public init(
        id: String,
        filename: String,
        originalTopic: String,
        vietnameseTitle: String,
        summary: String,
        iconName: String,
        colorHex: String,
        expectedRowCount: Int = 200
    ) {
        self.id = id
        self.filename = filename
        self.originalTopic = originalTopic
        self.vietnameseTitle = vietnameseTitle
        self.summary = summary
        self.iconName = iconName
        self.colorHex = colorHex
        self.expectedRowCount = expectedRowCount
    }
}

/// Bản ghi đã parse chuẩn từ 1 dòng trong CSV ForumFlash (6 cột bắt buộc — V24.1 §5)
public struct ForumFlashCSVRow: Sendable, Equatable {
    public let term: String
    public let definition: String
    public let partOfSpeech: String
    public let pattern: String
    public let examples: [String]
    public let topic: String
    public let sourceFile: String
    public let rowNumber: Int

    public var sourceID: String {
        "forumflash:\(sourceFile):\(rowNumber)"
    }
}

/// Kết quả parse một file CSV đơn lẻ
public struct ParsedForumFlashFile: Sendable, Equatable {
    public let spec: ForumFlashCollectionSpec
    public let rows: [ForumFlashCSVRow]
    public let errors: [String]
    public let isValidSchema: Bool
}

/// Kết quả quét thư mục nguồn / App Bundle tìm tất cả file `forumflash-*.csv`
public struct ForumFlashDiscoveryResult: Sendable, Equatable {
    public let specs: [ForumFlashCollectionSpec]
    public let discoveredFilenames: [String]
    public let missingOfficialFiles: [String]
    public let extraFilenames: [String]
}

/// Báo cáo chi tiết kết quả nhập dữ liệu ForumFlash (V24.1 §20)
public struct ForumFlashImportReport: Sendable, Equatable {
    public var filesDiscoveredCount: Int = 0
    public var filesProcessed: Int = 0
    public var validFilesCount: Int = 0
    public var invalidFilesCount: Int = 0
    public var validRowsCount: Int = 0
    public var invalidRowsCount: Int = 0
    public var insertedWordsCount: Int = 0
    public var existingWordsPreservedCount: Int = 0
    public var collectionsCreatedCount: Int = 0
    public var collectionsUpdatedCount: Int = 0
    public var duplicateTermsCount: Int = 0
    public var missingFiles: [String] = []
    public var rowCountsByFile: [String: Int] = [:]
    public var errors: [String] = []

    public init() {}
}

/// Actor nền thực hiện ghi SwiftData ngoài MainActor để tránh treo giao diện khi nạp 5.000 mục từ
@ModelActor
public actor ForumFlashBackgroundActor {
    public func runImport(
        parsedFiles: [ParsedForumFlashFile],
        discoveredCount: Int,
        missingFiles: [String],
        now: Date = Date()
    ) -> ForumFlashImportReport {
        ForumFlashImporter.executeImport(
            parsedFiles: parsedFiles,
            discoveredCount: discoveredCount,
            missingFiles: missingFiles,
            context: modelContext,
            now: now
        )
    }

    public func areCatalogTopicsReady(expectedFilenames: [String], sourceVersion: String) -> Bool {
        let existingTopics = (try? modelContext.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        return ForumFlashImporter.checkTopicsReady(
            existingTopics: existingTopics,
            expectedFilenames: expectedFilenames,
            sourceVersion: sourceVersion
        )
    }
}

/// Trình nhập & parser CSV RFC-4180 chuẩn cho toàn bộ thư viện ForumFlash (25 chủ đề · 5.000 mục từ/cụm từ — V24.1 & V24.2)
public enum ForumFlashImporter {

    public static let sourceName = "ForumFlash"
    public static let sourceVersion = "forumflash-v24.1"
    public static let expectedHeader = ["term", "definition", "part of speech", "pattern", "examples", "topic"]

    /// 25 Bộ từ ForumFlash chính thức khớp với 25 file CSV trong thư mục `Data/`
    public static let officialSpecs: [ForumFlashCollectionSpec] = [
        ForumFlashCollectionSpec(
            id: "cities-urban-life",
            filename: "forumflash-cities-urban-life.csv",
            originalTopic: "Cities & Urban Life",
            vietnameseTitle: "Thành phố & Đời sống đô thị",
            summary: "200 từ và cụm từ chủ đề quy hoạch đô thị, nhà ở, cộng đồng và nhịp sống thành phố.",
            iconName: "building.2.crop.circle.fill",
            colorHex: "0EA5E9"
        ),
        ForumFlashCollectionSpec(
            id: "crime-justice",
            filename: "forumflash-crime-justice.csv",
            originalTopic: "Crime & Justice",
            vietnameseTitle: "Tội phạm & Pháp luật",
            summary: "200 từ và cụm từ về luật pháp, tố tụng, an ninh và hệ thống tư pháp.",
            iconName: "scalemass.fill",
            colorHex: "6366F1"
        ),
        ForumFlashCollectionSpec(
            id: "culture-heritage",
            filename: "forumflash-culture-heritage.csv",
            originalTopic: "Culture & Heritage",
            vietnameseTitle: "Văn hóa & Di sản",
            summary: "200 từ và cụm từ về nghệ thuật, bản sắc văn hóa, truyền thống và bảo tồn di sản.",
            iconName: "theatermasks.fill",
            colorHex: "EC4899"
        ),
        ForumFlashCollectionSpec(
            id: "economy-consumerism",
            filename: "forumflash-economy-consumerism.csv",
            originalTopic: "Economy & Consumerism",
            vietnameseTitle: "Kinh tế & Tiêu dùng",
            summary: "200 từ và cụm từ về tài chính vĩ mô, thị trường, lạm phát và hành vi tiêu dùng.",
            iconName: "chart.pie.fill",
            colorHex: "D97706"
        ),
        ForumFlashCollectionSpec(
            id: "education-learning",
            filename: "forumflash-education-learning.csv",
            originalTopic: "Education & Learning",
            vietnameseTitle: "Giáo dục & Học tập",
            summary: "200 từ và cụm từ về giảng dạy, đánh giá năng lực, học thuật và đào tạo.",
            iconName: "graduationcap.fill",
            colorHex: "2563EB"
        ),
        ForumFlashCollectionSpec(
            id: "energy-resources",
            filename: "forumflash-energy-resources.csv",
            originalTopic: "Energy & Resources",
            vietnameseTitle: "Năng lượng & Tài nguyên",
            summary: "200 từ và cụm từ về điện lực, năng lượng tái tạo, nhiên liệu và khai thác tài nguyên.",
            iconName: "bolt.circle.fill",
            colorHex: "F59E0B"
        ),
        ForumFlashCollectionSpec(
            id: "environment-climate",
            filename: "forumflash-environment-climate.csv",
            originalTopic: "Environment & Climate",
            vietnameseTitle: "Môi trường & Khí hậu",
            summary: "200 từ và cụm từ về biến đổi khí hậu, phát thải, bảo tồn và phát triển bền vững.",
            iconName: "leaf.circle.fill",
            colorHex: "16A34A"
        ),
        ForumFlashCollectionSpec(
            id: "equality-social-change",
            filename: "forumflash-equality-social-change.csv",
            originalTopic: "Equality & Social Change",
            vietnameseTitle: "Bình đẳng & Biến đổi xã hội",
            summary: "200 từ và cụm từ về công bằng xã hội, quyền con người, hòa nhập và cải cách.",
            iconName: "person.3.fill",
            colorHex: "9333EA"
        ),
        ForumFlashCollectionSpec(
            id: "family-children",
            filename: "forumflash-family-children.csv",
            originalTopic: "Family & Children",
            vietnameseTitle: "Gia đình & Trẻ em",
            summary: "200 từ và cụm từ về cấu trúc gia đình, nuôi dạy con cái và gắn kết thế hệ.",
            iconName: "figure.2.and.child.holdinghands",
            colorHex: "F43F5E"
        ),
        ForumFlashCollectionSpec(
            id: "food-agriculture",
            filename: "forumflash-food-agriculture.csv",
            originalTopic: "Food & Agriculture",
            vietnameseTitle: "Thực phẩm & Nông nghiệp",
            summary: "200 từ và cụm từ về ẩm thực, an ninh lương thực, canh tác và chuỗi cung ứng nông sản.",
            iconName: "fork.knife.circle.fill",
            colorHex: "65A30D"
        ),
        ForumFlashCollectionSpec(
            id: "globalisation-trade",
            filename: "forumflash-globalisation-trade.csv",
            originalTopic: "Globalisation & Trade",
            vietnameseTitle: "Toàn cầu hóa & Thương mại",
            summary: "200 từ và cụm từ về thương mại quốc tế, chuỗi cung ứng, thuế quan và hội nhập kinh tế.",
            iconName: "globe.americas.fill",
            colorHex: "0284C7"
        ),
        ForumFlashCollectionSpec(
            id: "government-policy",
            filename: "forumflash-government-policy.csv",
            originalTopic: "Government & Policy",
            vietnameseTitle: "Chính phủ & Chính sách",
            summary: "200 từ và cụm từ về quản trị công, luật pháp, ngân sách và điều hành chính sách.",
            iconName: "building.columns.fill",
            colorHex: "4F46E5"
        ),
        ForumFlashCollectionSpec(
            id: "health-well-being",
            filename: "forumflash-health-well-being.csv",
            originalTopic: "Health & Well-being",
            vietnameseTitle: "Sức khỏe & Đời sống",
            summary: "200 từ và cụm từ về y tế cộng đồng, dinh dưỡng, phòng bệnh và sức khỏe tinh thần.",
            iconName: "heart.text.square.fill",
            colorHex: "E11D48"
        ),
        ForumFlashCollectionSpec(
            id: "housing-communities",
            filename: "forumflash-housing-communities.csv",
            originalTopic: "Housing & Communities",
            vietnameseTitle: "Nhà ở & Cộng đồng",
            summary: "200 từ và cụm từ về thị trường nhà ở, quy hoạch khu dân cư và phúc lợi cộng đồng.",
            iconName: "house.and.flag.fill",
            colorHex: "EA580C"
        ),
        ForumFlashCollectionSpec(
            id: "language-communication",
            filename: "forumflash-language-communication.csv",
            originalTopic: "Language & Communication",
            vietnameseTitle: "Ngôn ngữ & Giao tiếp",
            summary: "200 từ và cụm từ về ngôn ngữ học, kỹ năng diễn đạt, đa ngôn ngữ và truyền đạt.",
            iconName: "text.bubble.fill",
            colorHex: "0D9488"
        ),
        ForumFlashCollectionSpec(
            id: "media-advertising",
            filename: "forumflash-media-advertising.csv",
            originalTopic: "Media & Advertising",
            vietnameseTitle: "Truyền thông & Quảng cáo",
            summary: "200 từ và cụm từ về báo chí, mạng xã hội, tiếp thị và truyền thông đại chúng.",
            iconName: "megaphone.fill",
            colorHex: "DB2777"
        ),
        ForumFlashCollectionSpec(
            id: "oceans-water",
            filename: "forumflash-oceans-water.csv",
            originalTopic: "Oceans & Water",
            vietnameseTitle: "Đại dương & Nguồn nước",
            summary: "200 từ và cụm từ về hệ sinh thái biển, tài nguyên nước và bảo vệ đại dương.",
            iconName: "water.waves",
            colorHex: "0891B2"
        ),
        ForumFlashCollectionSpec(
            id: "personal-finance-household-life",
            filename: "forumflash-personal-finance-household-life.csv",
            originalTopic: "Personal Finance & Household Life",
            vietnameseTitle: "Tài chính cá nhân & Đời sống gia đình",
            summary: "200 từ và cụm từ về quản lý chi tiêu, tiết kiệm, nợ hộ gia đình và đời sống cá nhân.",
            iconName: "banknote.fill",
            colorHex: "059669"
        ),
        ForumFlashCollectionSpec(
            id: "population-migration",
            filename: "forumflash-population-migration.csv",
            originalTopic: "Population & Migration",
            vietnameseTitle: "Dân số & Di cư",
            summary: "200 từ và cụm từ về nhân khẩu học, già hóa dân số, đô thị hóa và dòng di cư.",
            iconName: "figure.walk.motion",
            colorHex: "7C3AED"
        ),
        ForumFlashCollectionSpec(
            id: "science-research",
            filename: "forumflash-science-research.csv",
            originalTopic: "Science & Research",
            vietnameseTitle: "Khoa học & Nghiên cứu",
            summary: "200 từ và cụm từ về phương pháp khoa học, thí nghiệm, công bố nghiên cứu và phát minh.",
            iconName: "atom",
            colorHex: "4338CA"
        ),
        ForumFlashCollectionSpec(
            id: "sport-active-lifestyles",
            filename: "forumflash-sport-active-lifestyles.csv",
            originalTopic: "Sport & Active Lifestyles",
            vietnameseTitle: "Thể thao & Lối sống năng động",
            summary: "200 từ và cụm từ về rèn luyện thể chất, thi đấu thể thao và thói quen vận động.",
            iconName: "figure.run.circle.fill",
            colorHex: "10B981"
        ),
        ForumFlashCollectionSpec(
            id: "technology-digital-life",
            filename: "forumflash-technology-digital-life.csv",
            originalTopic: "Technology & Digital Life",
            vietnameseTitle: "Công nghệ & Đời sống số",
            summary: "200 từ và cụm từ về AI, dữ liệu, bảo mật số và công nghệ hiện đại.",
            iconName: "cpu.fill",
            colorHex: "0284C7"
        ),
        ForumFlashCollectionSpec(
            id: "tourism-travel",
            filename: "forumflash-tourism-travel.csv",
            originalTopic: "Tourism & Travel",
            vietnameseTitle: "Du lịch & Lữ hành",
            summary: "200 từ và cụm từ về ngành du lịch, du lịch bền vững, trải nghiệm văn hóa và lữ hành.",
            iconName: "airplane.circle.fill",
            colorHex: "D97706"
        ),
        ForumFlashCollectionSpec(
            id: "transport-mobility",
            filename: "forumflash-transport-mobility.csv",
            originalTopic: "Transport & Mobility",
            vietnameseTitle: "Giao thông & Di chuyển",
            summary: "200 từ và cụm từ về hạ tầng giao thông, vận tải công cộng và di chuyển bền vững.",
            iconName: "tram.fill",
            colorHex: "0D9488"
        ),
        ForumFlashCollectionSpec(
            id: "work-employment",
            filename: "forumflash-work-employment.csv",
            originalTopic: "Work & Employment",
            vietnameseTitle: "Công việc & Việc làm",
            summary: "200 từ và cụm từ về thị trường lao động, tuyển dụng, thu nhập và môi trường công sở.",
            iconName: "briefcase.fill",
            colorHex: "8B5CF6"
        )
    ]

    // MARK: - 1. Stable Deterministic UUID & File Discovery

    /// Sinh UUID ổn định theo `stableKey` (FNV-1a 128-bit) để chống trùng bản ghi qua nhiều lần import.
    public static func deterministicUUID(for stableKey: String) -> UUID {
        func fnv1a64(_ input: String) -> UInt64 {
            var hash: UInt64 = 14_695_981_039_346_656_037
            for byte in input.utf8 {
                hash ^= UInt64(byte)
                hash &*= 1_099_511_628_211
            }
            return hash
        }

        let hi = fnv1a64("hi:" + stableKey)
        let lo = fnv1a64("lo:" + stableKey)

        var bytes: [UInt8] = [
            UInt8((hi >> 56) & 0xFF), UInt8((hi >> 48) & 0xFF),
            UInt8((hi >> 40) & 0xFF), UInt8((hi >> 32) & 0xFF),
            UInt8((hi >> 24) & 0xFF), UInt8((hi >> 16) & 0xFF),
            UInt8((hi >> 8) & 0xFF), UInt8(hi & 0xFF),
            UInt8((lo >> 56) & 0xFF), UInt8((lo >> 48) & 0xFF),
            UInt8((lo >> 40) & 0xFF), UInt8((lo >> 32) & 0xFF),
            UInt8((lo >> 24) & 0xFF), UInt8((lo >> 16) & 0xFF),
            UInt8((lo >> 8) & 0xFF), UInt8(lo & 0xFF)
        ]
        // Gắn version 4 & RFC 4122 variant bits hợp lệ
        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80

        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    private static var repositoryDataDirectoryURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Persistence
            .deletingLastPathComponent() // Services
            .deletingLastPathComponent() // VocabShield
            .deletingLastPathComponent() // Repo root (/Users/minhhuy/Scrollingo)
            .appendingPathComponent("Data", isDirectory: true)
    }

    /// Quét tất cả các file khớp mẫu `forumflash-*.csv` trong thư mục chỉ định hoặc trong Bundle + `Data/`.
    public static func discoverSpecs(in customDirectory: URL? = nil) -> ForumFlashDiscoveryResult {
        var foundFilenames = Set<String>()
        let fm = FileManager.default

        if let customDirectory {
            if let urls = try? fm.contentsOfDirectory(at: customDirectory, includingPropertiesForKeys: nil) {
                for url in urls {
                    let name = url.lastPathComponent
                    if name.hasPrefix("forumflash-") && name.hasSuffix(".csv") {
                        foundFilenames.insert(name)
                    }
                }
            }
        } else {
            let bundleCandidates: [Bundle] = [Bundle.main, Bundle(for: BundleFinder.self)]
            for bundle in bundleCandidates {
                for subdir in [nil, "Data", "ForumFlash"] as [String?] {
                    if let urls = bundle.urls(forResourcesWithExtension: "csv", subdirectory: subdir) {
                        for url in urls {
                            let name = url.lastPathComponent
                            if name.hasPrefix("forumflash-") && name.hasSuffix(".csv") {
                                foundFilenames.insert(name)
                            }
                        }
                    }
                }
            }

            if let urls = try? fm.contentsOfDirectory(at: repositoryDataDirectoryURL, includingPropertiesForKeys: nil) {
                for url in urls {
                    let name = url.lastPathComponent
                    if name.hasPrefix("forumflash-") && name.hasSuffix(".csv") {
                        foundFilenames.insert(name)
                    }
                }
            }
        }

        let officialNames = Set(officialSpecs.map(\.filename))
        let missingOfficial = officialSpecs.map(\.filename).filter { !foundFilenames.contains($0) }
        let extraNames = foundFilenames.filter { !officialNames.contains($0) }.sorted()

        var extraSpecs: [ForumFlashCollectionSpec] = []
        for extraFile in extraNames {
            let slug = extraFile
                .replacingOccurrences(of: "forumflash-", with: "")
                .replacingOccurrences(of: ".csv", with: "")
            let fallbackTopic = slug
                .split(separator: "-")
                .map { $0.capitalized }
                .joined(separator: " ")

            var resolvedTopic = fallbackTopic
            var rowCount = 0
            if let content = loadCSVContent(for: extraFile, customDirectory: customDirectory) {
                let parsed = parseCSV(content: content, filename: extraFile)
                rowCount = parsed.rows.count
                if let firstTopic = parsed.rows.first?.topic, !firstTopic.isEmpty {
                    resolvedTopic = firstTopic
                }
            }

            extraSpecs.append(
                ForumFlashCollectionSpec(
                    id: slug,
                    filename: extraFile,
                    originalTopic: resolvedTopic,
                    vietnameseTitle: resolvedTopic,
                    summary: "Bộ từ vựng ForumFlash chủ đề \(resolvedTopic) (\(rowCount) mục).",
                    iconName: "books.vertical.fill",
                    colorHex: "6366F1",
                    expectedRowCount: rowCount
                )
            )
        }

        return ForumFlashDiscoveryResult(
            specs: officialSpecs + extraSpecs,
            discoveredFilenames: foundFilenames.sorted(),
            missingOfficialFiles: missingOfficial,
            extraFilenames: extraNames
        )
    }

    // MARK: - 2. RFC-4180 Compliant CSV Parser (§5)

    /// Tách toàn bộ ma trận hàng/cột theo chuẩn RFC-4180 trên nền `UnicodeScalarView`:
    /// hỗ trợ UTF-8 BOM, CRLF (`\r\n`), LF (`\n`), dấu ngoặc kép `""`, dấu phẩy và xuống dòng bên trong dấu ngoặc kép.
    public static func parseRFC4180Matrix(_ rawText: String) -> [[String]] {
        let scalars = rawText.unicodeScalars
        var index = scalars.startIndex
        if index < scalars.endIndex && scalars[index] == "\u{FEFF}" {
            index = scalars.index(after: index)
        }

        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = String.UnicodeScalarView()
        var inQuotes = false

        while index < scalars.endIndex {
            let scalar = scalars[index]
            let nextIndex = scalars.index(after: index)

            if inQuotes {
                if scalar == "\"" {
                    if nextIndex < scalars.endIndex && scalars[nextIndex] == "\"" {
                        currentField.append("\"")
                        index = scalars.index(after: nextIndex)
                        continue
                    } else {
                        inQuotes = false
                    }
                } else {
                    currentField.append(scalar)
                }
            } else {
                if scalar == "\"" {
                    inQuotes = true
                } else if scalar == "," {
                    currentRow.append(String(currentField))
                    currentField.removeAll(keepingCapacity: true)
                } else if scalar == "\r" {
                    currentRow.append(String(currentField))
                    rows.append(currentRow)
                    currentRow.removeAll(keepingCapacity: true)
                    currentField.removeAll(keepingCapacity: true)
                    if nextIndex < scalars.endIndex && scalars[nextIndex] == "\n" {
                        index = scalars.index(after: nextIndex)
                        continue
                    }
                } else if scalar == "\n" {
                    currentRow.append(String(currentField))
                    rows.append(currentRow)
                    currentRow.removeAll(keepingCapacity: true)
                    currentField.removeAll(keepingCapacity: true)
                } else {
                    currentField.append(scalar)
                }
            }
            index = nextIndex
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(String(currentField))
            rows.append(currentRow)
        }
        return rows
    }

    /// Parse nội dung một file CSV ForumFlash có xác thực header 6 cột, Examples tách theo `|` và Pattern giữ nguyên bản.
    public static func parseCSV(
        content: String,
        filename: String
    ) -> (rows: [ForumFlashCSVRow], errors: [String]) {
        let matrix = parseRFC4180Matrix(content)
        guard let headerRow = matrix.first else {
            return ([], ["\(filename): File CSV rỗng."])
        }

        let normalizedHeader = headerRow.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        guard normalizedHeader == expectedHeader else {
            let missingCols = expectedHeader.filter { !normalizedHeader.contains($0) }
            let extraCols = normalizedHeader.filter { !expectedHeader.contains($0) }
            return ([], ["\(filename): Sai định dạng header CSV (\(headerRow)). Thiếu cột: \(missingCols); Cột dư: \(extraCols)."])
        }

        var parsedRows: [ForumFlashCSVRow] = []
        var errors: [String] = []

        for (offset, rawColumns) in matrix.dropFirst().enumerated() {
            // Bỏ qua dòng trống hoàn toàn ở cuối file
            if rawColumns.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                continue
            }

            let rowNumber = offset + 1
            guard rawColumns.count == 6 else {
                errors.append("\(filename) dòng \(rowNumber): Có \(rawColumns.count) cột (yêu cầu 6 cột).")
                continue
            }

            let term = rawColumns[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let definition = rawColumns[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let pos = rawColumns[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let pattern = rawColumns[3].trimmingCharacters(in: .whitespacesAndNewlines)
            let examplesRaw = rawColumns[4].trimmingCharacters(in: .whitespacesAndNewlines)
            let topic = rawColumns[5].trimmingCharacters(in: .whitespacesAndNewlines)

            guard !term.isEmpty, !definition.isEmpty, !pos.isEmpty, !pattern.isEmpty, !examplesRaw.isEmpty, !topic.isEmpty else {
                errors.append("\(filename) dòng \(rowNumber): Thiếu trường bắt buộc cho từ '\(term)'.")
                continue
            }

            // Xác minh delimiter `|` trước khi tách nhiều câu ví dụ; giữ nguyên cấu trúc câu gốc (TC07)
            let splitExamples: [String]
            if examplesRaw.contains("|") {
                splitExamples = examplesRaw
                    .components(separatedBy: "|")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            } else {
                splitExamples = [examplesRaw]
            }

            guard !splitExamples.isEmpty else {
                errors.append("\(filename) dòng \(rowNumber): Không tìm thấy câu ví dụ hợp lệ cho '\(term)'.")
                continue
            }

            parsedRows.append(
                ForumFlashCSVRow(
                    term: term,
                    definition: definition,
                    partOfSpeech: pos,
                    pattern: pattern,
                    examples: splitExamples,
                    topic: topic,
                    sourceFile: filename,
                    rowNumber: rowNumber
                )
            )
        }

        return (parsedRows, errors)
    }

    // MARK: - 3. Offline File Loader (Data/ & App Bundle)

    /// Đọc nội dung file CSV từ thư mục tuỳ chọn (nếu truyền), App Bundle (runtime iOS), hoặc thư mục chính thức `Data/` trong workspace.
    public static func loadCSVContent(for filename: String, customDirectory: URL? = nil) -> String? {
        if let customDirectory {
            let targetURL = customDirectory.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: targetURL.path),
               let text = try? String(contentsOf: targetURL, encoding: .utf8) {
                return text
            }
            return nil
        }

        let baseName = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension

        let bundleCandidates: [Bundle] = [Bundle.main, Bundle(for: BundleFinder.self)]
        for bundle in bundleCandidates {
            if let url = bundle.url(forResource: baseName, withExtension: ext)
                ?? bundle.url(forResource: baseName, withExtension: ext, subdirectory: "Data")
                ?? bundle.url(forResource: baseName, withExtension: ext, subdirectory: "ForumFlash") {
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    return text
                }
            }
        }

        // Thư mục dữ liệu chính thức `Data/` ở gốc repository (hoạt động cho unit tests / macOS host)
        let repoDataURL = repositoryDataDirectoryURL.appendingPathComponent(filename)
        if FileManager.default.fileExists(atPath: repoDataURL.path),
           let text = try? String(contentsOf: repoDataURL, encoding: .utf8) {
            return text
        }

        return nil
    }

    private final class BundleFinder {}

    // MARK: - 4. Off-Main-Thread Parsing & Background Coordinator

    @MainActor
    private static var activeBackgroundImportTask: Task<ForumFlashImportReport?, Never>? = nil

    public static func checkTopicsReady(
        existingTopics: [VocabularyTopic],
        expectedFilenames: [String],
        sourceVersion: String = ForumFlashImporter.sourceVersion
    ) -> Bool {
        guard !expectedFilenames.isEmpty else { return false }
        let forumFlashByFile = Dictionary(
            existingTopics
                .filter { $0.sourceName == sourceName }
                .compactMap { topic -> (String, VocabularyTopic)? in
                    guard let file = topic.sourceFile, !file.isEmpty else { return nil }
                    return (file, topic)
                },
            uniquingKeysWith: { first, _ in first }
        )

        return expectedFilenames.allSatisfy { filename in
            guard let topic = forumFlashByFile[filename] else { return false }
            let requiredCount = max(1, topic.catalogWordCount ?? 200)
            let fastCount = topic.cachedTotalWordsCount ?? topic.catalogWordCount ?? topic.words.count
            return topic.sourceVersion == sourceVersion
                && fastCount >= requiredCount
                && !(topic.vietnameseTitle ?? "").isEmpty
                && !(topic.collectionStableID ?? "").isEmpty
        }
    }

    /// Kiểm tra và nạp toàn bộ CSV ForumFlash trên nền (`@ModelActor` + parse off-main-thread) để không treo UI.
    @MainActor
    @discardableResult
    public static func ensureCatalogSeededInBackgroundIfNeeded(container: ModelContainer) async -> ForumFlashImportReport? {
        if let active = activeBackgroundImportTask {
            return await active.value
        }

        let task = Task<ForumFlashImportReport?, Never> {
            let backgroundActor = ForumFlashBackgroundActor(modelContainer: container)
            let discovery = discoverSpecs(in: nil)
            let expectedFiles = discovery.discoveredFilenames

            if await backgroundActor.areCatalogTopicsReady(expectedFilenames: expectedFiles, sourceVersion: sourceVersion) {
                return nil
            }

            let prepared = await Task.detached(priority: .userInitiated) {
                prepareParsedFiles(discovery: discovery, customDirectory: nil)
            }.value

            return await backgroundActor.runImport(
                parsedFiles: prepared.parsedFiles,
                discoveredCount: discovery.discoveredFilenames.count,
                missingFiles: prepared.missingFiles,
                now: Date()
            )
        }

        activeBackgroundImportTask = task
        let result = await task.value
        activeBackgroundImportTask = nil
        return result
    }

    /// Kiểm tra nhanh đồng bộ (dành cho test hoặc fallback đồng bộ) để không chạy lại nếu 25 bộ từ đã đủ.
    @MainActor
    @discardableResult
    public static func ensureCatalogSeededIfNeeded(
        context: ModelContext,
        customDirectory: URL? = nil
    ) -> ForumFlashImportReport? {
        let discovery = discoverSpecs(in: customDirectory)
        let existingTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        if checkTopicsReady(
            existingTopics: existingTopics,
            expectedFilenames: discovery.discoveredFilenames,
            sourceVersion: sourceVersion
        ) {
            return nil
        }
        return importAllBundledCSVFiles(context: context, customDirectory: customDirectory)
    }

    /// Parse trước toàn bộ CSV (thuần Swift value-type, có thể chạy ở background thread).
    public static func prepareParsedFiles(
        discovery: ForumFlashDiscoveryResult,
        customDirectory: URL? = nil
    ) -> (parsedFiles: [ParsedForumFlashFile], missingFiles: [String]) {
        var parsedFiles: [ParsedForumFlashFile] = []
        var missingFiles: [String] = []

        for spec in discovery.specs {
            guard let csvContent = loadCSVContent(for: spec.filename, customDirectory: customDirectory) else {
                missingFiles.append(spec.filename)
                continue
            }
            let parsed = parseCSV(content: csvContent, filename: spec.filename)
            let schemaValid = !parsed.rows.isEmpty && !parsed.errors.contains(where: { $0.contains("Sai định dạng header CSV") || $0.contains("File CSV rỗng") })
            parsedFiles.append(
                ParsedForumFlashFile(
                    spec: spec,
                    rows: parsed.rows,
                    errors: parsed.errors,
                    isValidSchema: schemaValid
                )
            )
        }
        return (parsedFiles, missingFiles)
    }

    /// Nhập toàn bộ các file CSV ForumFlash vào SwiftData theo cơ chế idempotent (TC01–TC15):
    /// - Tạo Built-in Collections ở trạng thái có sẵn (`isInMyLibrary = false`, `isEnabled = false` khi tạo mới).
    /// - Giữ nguyên `isInMyLibrary`, `isEnabled` khi cập nhật Collection đã có.
    /// - Bảo vệ tuyệt đối User Overrides (`isUserCustomized == true`) và toàn bộ `LearningProgress` + `ReviewRecord`.
    /// - Không xóa Collection/Word cũ nếu file nguồn bị thiếu.
    @MainActor
    @discardableResult
    public static func importAllBundledCSVFiles(
        context: ModelContext,
        customDirectory: URL? = nil,
        now: Date = Date()
    ) -> ForumFlashImportReport {
        let discovery = discoverSpecs(in: customDirectory)
        let prepared = prepareParsedFiles(discovery: discovery, customDirectory: customDirectory)
        return executeImport(
            parsedFiles: prepared.parsedFiles,
            discoveredCount: discovery.discoveredFilenames.count,
            missingFiles: prepared.missingFiles,
            context: context,
            now: now
        )
    }

    /// Lõi ghi SwiftData idempotent dùng chung cho cả `@MainActor` và `@ModelActor`.
    public static func executeImport(
        parsedFiles: [ParsedForumFlashFile],
        discoveredCount: Int,
        missingFiles: [String],
        context: ModelContext,
        now: Date = Date()
    ) -> ForumFlashImportReport {
        var report = ForumFlashImportReport()
        report.filesDiscoveredCount = discoveredCount
        report.missingFiles = missingFiles
        for missing in missingFiles {
            report.errors.append("File nguồn không khả dụng: \(missing)")
        }

        let existingTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        var topicByStableID: [String: VocabularyTopic] = [:]
        var topicBySourceFile: [String: VocabularyTopic] = [:]
        var topicByOriginalName: [String: VocabularyTopic] = [:]
        for topic in existingTopics {
            if let sid = topic.collectionStableID, !sid.isEmpty {
                topicByStableID[sid] = topic
            }
            if let file = topic.sourceFile, !file.isEmpty {
                topicBySourceFile[file] = topic
            }
            if let orig = topic.originalTopicName, !orig.isEmpty {
                topicByOriginalName[orig.lowercased()] = topic
            }
            topicByOriginalName[topic.name.lowercased()] = topic
        }

        let existingWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var wordBySourceID: [String: VocabularyWord] = [:]
        for w in existingWords {
            if let sid = w.sourceID, !sid.isEmpty {
                wordBySourceID[sid] = w
            }
        }

        var seenCSVTermsGlobal = Set<String>()

        for fileBundle in parsedFiles {
            let spec = fileBundle.spec
            report.filesProcessed += 1
            report.validRowsCount += fileBundle.rows.count
            report.invalidRowsCount += fileBundle.errors.count
            report.errors.append(contentsOf: fileBundle.errors)
            report.rowCountsByFile[spec.filename] = fileBundle.rows.count

            guard !fileBundle.rows.isEmpty else {
                report.invalidFilesCount += 1
                continue
            }
            report.validFilesCount += 1

            let collection: VocabularyTopic
            if let existingCol = topicByStableID[spec.stableCollectionID]
                ?? topicBySourceFile[spec.filename]
                ?? topicByOriginalName[spec.originalTopic.lowercased()] {
                collection = existingCol
                collection.isDefault = true
                collection.sourceTypeRaw = CollectionSourceType.builtIn.rawValue
                collection.collectionStableID = spec.stableCollectionID
                collection.vietnameseTitle = spec.vietnameseTitle
                collection.originalTopicName = spec.originalTopic
                collection.sourceName = sourceName
                collection.sourceFile = spec.filename
                collection.sourceVersion = sourceVersion
                collection.catalogWordCount = fileBundle.rows.count
                collection.illustrationAssetName = "collection_sticker_\(spec.id)"
                if (collection.summaryText ?? "").isEmpty {
                    collection.summaryText = spec.summary
                }
                if collection.iconName.isEmpty {
                    collection.iconName = spec.iconName
                }
                if collection.colorHex.isEmpty {
                    collection.colorHex = spec.colorHex
                }
                report.collectionsUpdatedCount += 1
            } else {
                let newCol = VocabularyTopic(
                    id: deterministicUUID(for: "topic:\(spec.stableCollectionID)"),
                    name: spec.originalTopic,
                    iconName: spec.iconName,
                    colorHex: spec.colorHex,
                    isDefault: true,
                    isEnabled: false,
                    isInMyLibrary: false,
                    sourceTypeRaw: CollectionSourceType.builtIn.rawValue,
                    summaryText: spec.summary,
                    collectionStableID: spec.stableCollectionID,
                    vietnameseTitle: spec.vietnameseTitle,
                    originalTopicName: spec.originalTopic,
                    sourceName: sourceName,
                    sourceFile: spec.filename,
                    sourceVersion: sourceVersion,
                    catalogWordCount: fileBundle.rows.count,
                    illustrationAssetName: "collection_sticker_\(spec.id)"
                )
                context.insert(newCol)
                collection = newCol
                topicByStableID[spec.stableCollectionID] = newCol
                topicBySourceFile[spec.filename] = newCol
                topicByOriginalName[spec.originalTopic.lowercased()] = newCol
                report.collectionsCreatedCount += 1
            }

            var existingLinkedIDs = Set(collection.words.map(\.id))

            for row in fileBundle.rows {
                let termKey = row.term.lowercased()
                if seenCSVTermsGlobal.contains(termKey) {
                    report.duplicateTermsCount += 1
                } else {
                    seenCSVTermsGlobal.insert(termKey)
                }

                let sid = row.sourceID
                if let existingWord = wordBySourceID[sid] {
                    // Đã tồn tại bản ghi nguồn này -> idempotent: giữ nguyên tiến độ & ReviewRecord (TC11, TC13)
                    if !existingLinkedIDs.contains(existingWord.id) {
                        collection.words.append(existingWord)
                        existingLinkedIDs.insert(existingWord.id)
                    }
                    // Bảo vệ User Overrides: chỉ cập nhật các trường nguồn còn trống khi người dùng chưa chỉnh sửa (TC12)
                    if existingWord.isUserCustomized != true {
                        if (existingWord.usagePattern ?? "").isEmpty {
                            existingWord.usagePattern = row.pattern
                            existingWord.grammarPattern = row.pattern
                        }
                        if (existingWord.collocationsRaw ?? "").isEmpty {
                            let extracted = CollocationExtractor.extractCollocations(term: existingWord.word, pattern: row.pattern)
                            if !extracted.isEmpty {
                                existingWord.collocationsRaw = extracted.joined(separator: "|")
                            }
                        }
                        if (existingWord.additionalExamplesRaw ?? "").isEmpty && row.examples.count > 1 {
                            existingWord.additionalExamplesRaw = row.examples.dropFirst().joined(separator: " | ")
                        }
                        if (existingWord.sourceVersion ?? "") != sourceVersion {
                            existingWord.sourceVersion = sourceVersion
                        }
                        if let verifiedIPA = VerifiedIPALexicon.lookup(word: existingWord.word, partOfSpeech: existingWord.partOfSpeech) {
                            let curatedStrict = VerifiedIPALexicon.curatedLookupStrict(word: existingWord.word, partOfSpeech: existingWord.partOfSpeech)
                            let isStaleWiktionary = (existingWord.ipaSource ?? "").contains("Wiktionary IPA-Dict")
                            if let curated = curatedStrict, isStaleWiktionary {
                                if !curated.uk.isEmpty { existingWord.ipaUK = curated.uk }
                                if !curated.us.isEmpty { existingWord.ipaUS = curated.us }
                                existingWord.ipaSource = curated.source
                                let primary = !curated.us.isEmpty ? curated.us : curated.uk
                                if !primary.isEmpty { existingWord.ipa = primary }
                            } else {
                                if (existingWord.ipaUK ?? "").isEmpty && !verifiedIPA.uk.isEmpty {
                                    existingWord.ipaUK = verifiedIPA.uk
                                }
                                if (existingWord.ipaUS ?? "").isEmpty && !verifiedIPA.us.isEmpty {
                                    existingWord.ipaUS = verifiedIPA.us
                                }
                                if (existingWord.ipaSource ?? "").isEmpty {
                                    existingWord.ipaSource = verifiedIPA.source
                                }
                                if existingWord.ipa.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    let primary = !verifiedIPA.us.isEmpty ? verifiedIPA.us : verifiedIPA.uk
                                    if !primary.isEmpty {
                                        existingWord.ipa = primary
                                    }
                                }
                            }
                        }
                    }
                    report.existingWordsPreservedCount += 1
                } else {
                    let primaryEx = row.examples.first ?? ""
                    let extraExRaw = row.examples.count > 1
                        ? row.examples.dropFirst().joined(separator: " | ")
                        : nil
                    let verifiedIPA = VerifiedIPALexicon.lookup(word: row.term, partOfSpeech: row.partOfSpeech)
                    let primaryIPA = verifiedIPA.map { !$0.us.isEmpty ? $0.us : $0.uk } ?? ""
                    let extractedCollocations = CollocationExtractor.extractCollocations(
                        term: row.term,
                        pattern: row.pattern
                    )

                    let newWord = VocabularyWord(
                        id: deterministicUUID(for: "word:\(sid)"),
                        word: row.term,
                        partOfSpeech: row.partOfSpeech,
                        ipa: primaryIPA,
                        vietnameseMeaning: row.definition,
                        englishDefinition: nil,
                        exampleSentence: primaryEx,
                        exampleTranslation: "",
                        isFavorite: false,
                        learningStatusRaw: "new",
                        repetitionLevel: 0,
                        intervalDays: 0,
                        multipleChoicePassed: false,
                        writingPassed: false,
                        speakingPassed: false,
                        cefrLevel: nil,
                        familiarizationStateRaw: FamiliarizationState.unseen.rawValue,
                        collocationsRaw: extractedCollocations.isEmpty ? nil : extractedCollocations.joined(separator: "|"),
                        grammarPattern: row.pattern,
                        senseIdentifier: "ff.\(spec.id).\(row.rowNumber)",
                        usagePattern: row.pattern,
                        additionalExamplesRaw: extraExRaw,
                        sourceID: sid,
                        sourceName: sourceName,
                        sourceFile: spec.filename,
                        sourceRowID: row.rowNumber,
                        sourceVersion: sourceVersion,
                        importedAt: now,
                        isUserCustomized: false,
                        ipaUK: verifiedIPA.flatMap { $0.uk.isEmpty ? nil : $0.uk },
                        ipaUS: verifiedIPA.flatMap { $0.us.isEmpty ? nil : $0.us },
                        ipaSource: verifiedIPA?.source,
                        createdAt: now,
                        nextReviewAt: now,
                        topics: [collection]
                    )
                    context.insert(newWord)
                    wordBySourceID[sid] = newWord
                    existingLinkedIDs.insert(newWord.id)
                    report.insertedWordsCount += 1
                }
            }
        }

        try? context.save()

        // V25.0: Cập nhật cached summary counts cho toàn bộ các Collection ForumFlash vừa chạm tới
        var updatedSummaryIDs = Set<UUID>()
        for fileBundle in parsedFiles {
            if let col = topicByStableID[fileBundle.spec.stableCollectionID] ?? topicBySourceFile[fileBundle.spec.filename],
               updatedSummaryIDs.insert(col.id).inserted {
                col.recalculateCachedSummary(now: now)
            }
        }
        try? context.save()

        return report
    }
}

/// Báo cáo kết quả kiểm tra và dọn bản ghi trùng lặp an toàn trong ForumFlash (V25.0)
public struct ForumFlashDuplicateAuditReport: Sendable, Equatable {
    public var duplicateMembershipsRemovedCount: Int = 0
    public var duplicateWordsMergedCount: Int = 0
    public var protectedCustomizedOrPracticedSkippedCount: Int = 0
    public var topicsRecalculatedCount: Int = 0
}

public extension ForumFlashImporter {
    /// Kiểm tra an toàn các liên kết trùng trong `topic.words` và các từ ForumFlash trùng `sourceID` chưa từng học/chỉnh sửa.
    /// Không bao giờ xóa bản ghi đã có tiến độ (`hasPracticed`), có `ReviewRecord`, hoặc đã được người dùng chỉnh sửa (`isUserCustomized == true`).
    @MainActor
    @discardableResult
    static func auditAndCleanSafeDuplicates(
        context: ModelContext,
        now: Date = Date()
    ) -> ForumFlashDuplicateAuditReport {
        var audit = ForumFlashDuplicateAuditReport()

        let topics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        for topic in topics {
            var seenWordIDs = Set<UUID>()
            var uniqueWords: [VocabularyWord] = []
            uniqueWords.reserveCapacity(topic.words.count)

            for word in topic.words {
                if seenWordIDs.insert(word.id).inserted {
                    uniqueWords.append(word)
                } else {
                    audit.duplicateMembershipsRemovedCount += 1
                }
            }
            if uniqueWords.count != topic.words.count {
                topic.words = uniqueWords
            }
        }

        let words = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var bySourceID: [String: [VocabularyWord]] = [:]
        for word in words {
            if let sid = word.sourceID?.trimmingCharacters(in: .whitespacesAndNewlines), !sid.isEmpty {
                bySourceID[sid, default: []].append(word)
            }
        }

        for (_, group) in bySourceID where group.count > 1 {
            let sorted = group.sorted { lhs, rhs in
                let lhsProtected = lhs.hasPracticed || (lhs.isUserCustomized ?? false) || !lhs.reviewRecords.isEmpty
                let rhsProtected = rhs.hasPracticed || (rhs.isUserCustomized ?? false) || !rhs.reviewRecords.isEmpty
                if lhsProtected != rhsProtected {
                    return lhsProtected && !rhsProtected
                }
                if lhs.repetitionLevel != rhs.repetitionLevel {
                    return lhs.repetitionLevel > rhs.repetitionLevel
                }
                return lhs.createdAt < rhs.createdAt
            }

            guard let keeper = sorted.first else { continue }
            var keeperTopicIDs = Set(keeper.topics.map(\.id))

            for duplicate in sorted.dropFirst() {
                let isProtected = duplicate.hasPracticed
                    || (duplicate.isUserCustomized ?? false)
                    || !duplicate.reviewRecords.isEmpty
                if isProtected {
                    audit.protectedCustomizedOrPracticedSkippedCount += 1
                    continue
                }

                for topic in duplicate.topics where !keeperTopicIDs.contains(topic.id) {
                    keeper.topics.append(topic)
                    keeperTopicIDs.insert(topic.id)
                }
                duplicate.topics = []
                context.delete(duplicate)
                audit.duplicateWordsMergedCount += 1
            }
        }

        for topic in topics {
            topic.recalculateCachedSummary(now: now)
            audit.topicsRecalculatedCount += 1
        }

        try? context.save()
        return audit
    }
}
