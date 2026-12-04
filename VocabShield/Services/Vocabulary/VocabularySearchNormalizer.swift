import Foundation

/// Chuẩn hóa văn bản tìm kiếm offline (không phân biệt hoa/thường, bỏ dấu tiếng Việt, `đ -> d`, gọn khoảng trắng)
/// và cung cấp bộ lọc + sắp xếp thuần hàm không làm ghi đè `sortOrder` thủ công.
public enum VocabularySearchNormalizer {
    public static func normalize(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let replacedD = trimmed
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
        let folded = replacedD.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "vi_VN"))
        let components = folded.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        return components.joined(separator: " ")
    }

    public static func matchesQuery(_ candidate: String, normalizedQuery: String) -> Bool {
        guard !normalizedQuery.isEmpty else { return true }
        return normalize(candidate).contains(normalizedQuery)
    }

    public static func matchesWord(
        _ word: VocabularyWord,
        query: String,
        collectionTitle: String? = nil
    ) -> Bool {
        let normalizedQuery = normalize(query)
        guard !normalizedQuery.isEmpty else { return true }

        let resolvedCEFR = CEFRLevelClassifier.effectiveCEFRLevel(for: word).code
        var candidates: [String] = [
            word.word,
            word.vietnameseMeaning,
            word.explanationText,
            word.exampleSentence,
            word.exampleTranslation,
            word.displayPartOfSpeech,
            word.ipa,
            word.ipaUS ?? "",
            word.ipaUK ?? "",
            resolvedCEFR,
            collectionTitle ?? ""
        ]
        candidates.append(contentsOf: word.topics.map(\.displayTitle))
        candidates.append(contentsOf: word.topics.map(\.name))

        return candidates.contains { !$0.isEmpty && matchesQuery($0, normalizedQuery: normalizedQuery) }
    }

    public static func matchesCollection(_ collection: VocabularyTopic, query: String) -> Bool {
        let normalizedQuery = normalize(query)
        guard !normalizedQuery.isEmpty else { return true }

        if matchesQuery(collection.displayTitle, normalizedQuery: normalizedQuery) ||
            matchesQuery(collection.name, normalizedQuery: normalizedQuery) {
            return true
        }
        return collection.words.contains { matchesWord($0, query: query, collectionTitle: collection.displayTitle) }
    }
}

/// Tiêu chí sắp xếp Collection trên Trang chủ (thuần hàm hiển thị — KHÔNG ghi đè `sortOrder` cá nhân).
public enum HomeCollectionSortOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case manualOrder = "manual"
    case duePriority = "duePriority"
    case progressAscending = "progressAscending"
    case alphabetical = "alphabetical"
    case wordCountDescending = "wordCountDescending"

    public static let storageKey = "scrollingo_home_collection_sort_option"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .manualOrder: return "Thứ tự cá nhân"
        case .duePriority: return "Cần ôn trước"
        case .progressAscending: return "Tiến độ học"
        case .alphabetical: return "A–Z"
        case .wordCountDescending: return "Số lượng từ"
        }
    }

    public func sort(_ collections: [VocabularyTopic], now: Date = Date()) -> [VocabularyTopic] {
        switch self {
        case .manualOrder:
            return collections.sorted { lhs, rhs in
                if lhs.effectiveSortOrder != rhs.effectiveSortOrder {
                    return lhs.effectiveSortOrder < rhs.effectiveSortOrder
                }
                if lhs.createdAt != rhs.createdAt {
                    return lhs.createdAt < rhs.createdAt
                }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        case .duePriority:
            return collections.sorted { lhs, rhs in
                let lhsDue = lhs.words.filter { $0.memoryLevel != .newWord && $0.isEligibleForActiveStudy && ($0.nextReviewAt <= now || $0.needsExtraReview == true) }.count
                let rhsDue = rhs.words.filter { $0.memoryLevel != .newWord && $0.isEligibleForActiveStudy && ($0.nextReviewAt <= now || $0.needsExtraReview == true) }.count
                if lhsDue != rhsDue { return lhsDue > rhsDue }
                return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
            }

        case .progressAscending:
            return collections.sorted { lhs, rhs in
                if abs(lhs.fastProgressFraction - rhs.fastProgressFraction) > 0.0001 {
                    return lhs.fastProgressFraction < rhs.fastProgressFraction
                }
                return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
            }

        case .alphabetical:
            return collections.sorted { lhs, rhs in
                let cmp = lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        case .wordCountDescending:
            return collections.sorted { lhs, rhs in
                let lCount = lhs.fastTotalWordsCount
                let rCount = rhs.fastTotalWordsCount
                if lCount != rCount { return lCount > rCount }
                return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
            }
        }
    }
}

/// Tiêu chí sắp xếp danh sách từ trong Collection (thuần hàm hiển thị, giữ nguyên từ khóa tìm kiếm).
public enum CollectionWordSortOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case studyOrder = "studyOrder"
    case alphabetical = "alphabetical"
    case memoryAscending = "memoryAscending"
    case cefrAscending = "cefrAscending"
    case dueSoonest = "dueSoonest"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .studyOrder: return "Thứ tự bài học"
        case .alphabetical: return "A–Z"
        case .memoryAscending: return "Bậc ghi nhớ"
        case .cefrAscending: return "Trình độ CEFR"
        case .dueSoonest: return "Đến hạn ôn"
        }
    }

    public func sort(_ words: [VocabularyWord], now: Date = Date()) -> [VocabularyWord] {
        switch self {
        case .studyOrder:
            return words

        case .alphabetical:
            return words.sorted { lhs, rhs in
                let cmp = lhs.word.localizedCaseInsensitiveCompare(rhs.word)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        case .memoryAscending:
            return words.sorted { lhs, rhs in
                if lhs.memoryLevel.rawValue != rhs.memoryLevel.rawValue {
                    return lhs.memoryLevel.rawValue < rhs.memoryLevel.rawValue
                }
                return lhs.word.localizedCaseInsensitiveCompare(rhs.word) == .orderedAscending
            }

        case .cefrAscending:
            let order: [CEFRLevel: Int] = [.a1: 0, .a2: 1, .b1: 2, .b2: 3, .c1: 4, .c2: 5]
            return words.sorted { lhs, rhs in
                let lCode = CEFRLevelClassifier.effectiveCEFRLevel(for: lhs)
                let rCode = CEFRLevelClassifier.effectiveCEFRLevel(for: rhs)
                let lRank = order[lCode] ?? 99
                let rRank = order[rCode] ?? 99
                if lRank != rRank { return lRank < rRank }
                return lhs.word.localizedCaseInsensitiveCompare(rhs.word) == .orderedAscending
            }

        case .dueSoonest:
            return words.sorted { lhs, rhs in
                let lDue = lhs.memoryLevel != .newWord && (lhs.nextReviewAt <= now || lhs.needsExtraReview == true)
                let rDue = rhs.memoryLevel != .newWord && (rhs.nextReviewAt <= now || rhs.needsExtraReview == true)
                if lDue != rDue { return lDue && !rDue }
                if lhs.nextReviewAt != rhs.nextReviewAt {
                    return lhs.nextReviewAt < rhs.nextReviewAt
                }
                return lhs.word.localizedCaseInsensitiveCompare(rhs.word) == .orderedAscending
            }
        }
    }
}
