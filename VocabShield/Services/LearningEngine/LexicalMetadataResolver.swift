import Foundation
import SwiftData

// MARK: - V56.0 Lexical Metadata Resolver, Faithful IPA & Pre-Lesson Content Audit (§2, §3, §6, §8)

/// Mô tả từ loại tiếng Việt đầy đủ kèm các đặc điểm ngữ pháp đã xác minh từ dữ liệu nguồn (không suy đoán từ mặt chữ).
public struct PartOfSpeechDescriptor: Equatable, Sendable {
    public static let missingPlaceholder = "Chưa có từ loại đã xác minh"

    public let rawSource: String
    /// Nhãn tiếng Việt đầy đủ (VD: "Danh từ", "Động từ", "Cụm danh từ", "Thành ngữ") hoặc `missingPlaceholder` nếu chưa xác minh.
    public let displayLabel: String
    /// Nhãn tiếng Việt chuẩn hoá không chứa placeholder (rỗng nếu không xác minh).
    public let verifiedVietnameseName: String
    /// Đặc điểm ngữ pháp đã xác minh từ metadata nguồn (VD: ["đếm được"], ["không đếm được"], ["nội động từ"]).
    public let verifiedGrammaticalTraits: [String]
    /// True khi nguồn có từ loại đơn nghĩa hợp lệ đã nhận diện (không bị gộp lẫn kiểu "Danh từ/Động từ").
    public let isVerified: Bool
    /// True khi nguồn gộp nhiều từ loại cùng lúc (VD: "noun/verb", "Danh từ/Động từ") mà chưa tách nghĩa.
    public let isMergedAmbiguousPOS: Bool

    public var displayLineWithTraits: String {
        guard isVerified else { return displayLabel }
        guard !verifiedGrammaticalTraits.isEmpty else { return verifiedVietnameseName }
        return "\(verifiedVietnameseName) (\(verifiedGrammaticalTraits.joined(separator: ", ")))"
    }
}

/// Thông tin biến thể chia dạng xuất hiện trong câu ví dụ so với từ gốc (§3).
public struct InflectedSurfaceFormInfo: Equatable, Sendable {
    public let baseTerm: String
    public let surfaceFormInExample: String
    public let explanationNote: String
    public let verifiedUSIPA: String?
    public let verifiedUKIPA: String?
}

/// Thông tin phiên âm Anh–Mỹ (US) và Anh–Anh (UK) đã xác minh, giữ nguyên ký hiệu IPA nguồn (§3, §6).
public struct PronunciationDescriptor: Equatable, Sendable {
    public static let missingUSPlaceholder = "Chưa có phiên âm Anh–Mỹ (US) đã xác minh"
    public static let missingUKPlaceholder = "Chưa có phiên âm Anh–Anh (UK) đã xác minh"

    public let baseTerm: String
    public let usIPA: String?
    public let ukIPA: String?
    public let usSource: String?
    public let ukSource: String?
    public let isUSVerified: Bool
    public let isUKVerified: Bool
    public let unverifiedReason: String?
    public let isMalformedData: Bool
    public let areBothVerifiedAndIdentical: Bool
    public let inflectedFormInfo: InflectedSurfaceFormInfo?

    public var hasAnyVerifiedIPA: Bool {
        (isUSVerified && usIPA != nil) || (isUKVerified && ukIPA != nil)
    }

    public var hasBothVerifiedIPA: Bool {
        (isUSVerified && usIPA != nil) && (isUKVerified && ukIPA != nil)
    }

    public var usDisplayText: String {
        if isUSVerified, let usIPA, !usIPA.isEmpty {
            return usIPA
        }
        return Self.missingUSPlaceholder
    }

    public var ukDisplayText: String {
        if isUKVerified, let ukIPA, !ukIPA.isEmpty {
            return ukIPA
        }
        return Self.missingUKPlaceholder
    }

    /// Chuỗi IPA chuẩn hóa theo chuẩn Oxford / SGK Tiếng Anh phổ thông Việt Nam (dễ nhìn, dùng `·` phân âm tiết).
    public var usFamiliarIPA: String? {
        guard isUSVerified, let usIPA, !usIPA.isEmpty else { return nil }
        let formatted = IPAFormatter.vietnameseFamiliarIPA(usIPA, includeSlashes: true)
        return formatted.isEmpty ? nil : formatted
    }

    public var ukFamiliarIPA: String? {
        guard isUKVerified, let ukIPA, !ukIPA.isEmpty else { return nil }
        let formatted = IPAFormatter.vietnameseFamiliarIPA(ukIPA, includeSlashes: true)
        return formatted.isEmpty ? nil : formatted
    }

    /// Gợi ý đọc theo âm tiết quen mắt với người Việt (VIẾT HOA âm tiết trọng âm chính).
    public var usReadingGuide: String? {
        guard isUSVerified, let usIPA, !usIPA.isEmpty else { return nil }
        return IPAFormatter.vietnameseReadingGuide(for: usIPA)
    }

    public var ukReadingGuide: String? {
        guard isUKVerified, let ukIPA, !ukIPA.isEmpty else { return nil }
        return IPAFormatter.vietnameseReadingGuide(for: ukIPA)
    }

    public func vietnameseSoundTips(for accent: PronunciationAccent) -> [String] {
        switch accent {
        case .us:
            guard isUSVerified, let usIPA, !usIPA.isEmpty else { return [] }
            return IPAFormatter.vietnameseKeySoundTips(for: usIPA)
        case .uk:
            guard isUKVerified, let ukIPA, !ukIPA.isEmpty else { return [] }
            return IPAFormatter.vietnameseKeySoundTips(for: ukIPA)
        }
    }
}

/// Nghĩa/cách dùng khác đã xác minh của cùng một từ để hiển thị tách biệt dưới phần mở rộng (§2).
public struct VerifiedAlternativeSenseItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let partOfSpeechLabel: String
    public let grammaticalTraits: [String]
    public let vietnameseMeaning: String
    public let explanation: String
    public let exampleSentence: String
    public let exampleTranslation: String
    public let usIPA: String?
    public let ukIPA: String?
}

/// Mức phân loại kiểm định nội dung trước bài học (§8).
public enum LexicalValidationTier: String, Codable, CaseIterable, Sendable {
    case blockingError = "blockingError"
    case needsReview = "needsReview"
    case passedChecks = "passedChecks"

    public var vietnameseTitle: String {
        switch self {
        case .blockingError: return "Lỗi chặn sử dụng"
        case .needsReview: return "Cần rà soát"
        case .passedChecks: return "Đạt các kiểm tra đã thực hiện"
        }
    }
}

/// Kết quả kiểm tra trước bài học cho một mục từ vựng (§8).
public struct LexicalContentAuditItemReport: Equatable, Sendable {
    public let term: String
    public let tier: LexicalValidationTier
    public let posDescriptor: PartOfSpeechDescriptor
    public let pronunciationDescriptor: PronunciationDescriptor
    public let hasUSAudio: Bool
    public let hasUKAudio: Bool
    public let issues: [String]

    public var canRunPronunciationOrSpeakingCheck: Bool {
        tier != .blockingError && (
            (pronunciationDescriptor.isUSVerified && hasUSAudio) ||
            (pronunciationDescriptor.isUKVerified && hasUKAudio)
        )
    }

    public var canRunPOSDependentExercise: Bool {
        posDescriptor.isVerified && !posDescriptor.isMergedAmbiguousPOS && tier != .blockingError
    }
}

/// Tổng hợp kiểm toán kho từ vựng theo §8 & §10.
public struct LexicalDatasetAuditSummary: Equatable, Sendable {
    public var totalAuditedCount: Int = 0
    public var passedChecksCount: Int = 0
    public var needsReviewCount: Int = 0
    public var blockingErrorCount: Int = 0
    public var missingVerifiedPOSCount: Int = 0
    public var missingVerifiedUSIPACount: Int = 0
    public var missingVerifiedUKIPACount: Int = 0
    public var phraseCitationUnverifiedCount: Int = 0
    public var withAnyVerifiedAudioCount: Int = 0
    public var withStrictBothAudioCount: Int = 0

    public init() {}
}

public enum LexicalMetadataResolver {

    /// Danh sách từ đồng hình khác âm (heteronym) có cách đọc phụ thuộc từ loại/nghĩa — cấm gán bừa IPA khi chưa khớp từ loại xác minh.
    public static let heteronymTerms: Set<String> = [
        "record", "project", "conduct", "attribute", "extract", "export", "import",
        "protest", "rebel", "convict", "console", "ferment", "exploit", "convert",
        "compress", "discharge", "transplant", "discard", "moderate", "articulate",
        "elaborate", "separate", "estimate", "graduate", "advocate", "delegate",
        "address", "buffet", "suspect", "refund", "upgrade", "update", "compact",
        "frequent", "lead", "live", "read", "wind", "use", "house", "close",
        "present", "produce", "contract", "conflict", "increase", "decrease",
        "survey", "wound", "tear", "bow", "row", "minute", "desert", "content",
        "object", "subject", "permit", "progress", "transport", "digest", "contrast",
        "insult", "perfect", "alternate", "intimate", "appropriate", "invalid"
    ]

    /// Một số cặp biến thể bất quy tắc cơ bản để nhận diện dạng từ đang xuất hiện trong câu ví dụ.
    private static let irregularBaseBySurface: [String: String] = [
        "ran": "run", "running": "run",
        "children": "child", "men": "man", "women": "woman", "people": "person",
        "mice": "mouse", "teeth": "tooth", "feet": "foot", "geese": "goose",
        "wrote": "write", "written": "write", "writing": "write",
        "spoke": "speak", "spoken": "speak", "speaking": "speak",
        "took": "take", "taken": "take", "taking": "take",
        "gave": "give", "given": "give", "giving": "give",
        "made": "make", "making": "make",
        "built": "build", "building": "build",
        "taught": "teach", "brought": "bring", "bought": "buy", "caught": "catch",
        "fought": "fight", "thought": "think", "sought": "seek",
        "went": "go", "gone": "go", "going": "go",
        "had": "have", "having": "have",
        "driven": "drive", "drove": "drive", "driving": "drive",
        "broke": "break", "broken": "break", "chose": "choose", "chosen": "choose",
        "fell": "fall", "fallen": "fall", "felt": "feel",
        "kept": "keep", "left": "leave", "lost": "lose", "paid": "pay",
        "said": "say", "sold": "sell", "sent": "send", "spent": "spend",
        "stood": "stand", "understood": "understand", "won": "win",
        "held": "hold", "found": "find", "led": "lead", "fed": "feed",
        "read": "read", "met": "meet", "sat": "sit", "slept": "sleep"
    ]

    // MARK: - 1. Part of Speech (Từ loại tiếng Việt đầy đủ + Đặc điểm ngữ pháp xác minh)

    /// Chuẩn hóa chuỗi từ loại ngắn thành tên tiếng Việt đầy đủ (dùng cho cả UI và `VocabularyWord.displayPartOfSpeech`).
    /// Trả về `nil` nếu rỗng hoặc không nhận diện được/bị gộp lẫn.
    public static func canonicalVietnamesePOS(from raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Kiểm tra trường hợp gộp nhiều từ loại cùng lúc kiểu "Danh từ/Động từ" hoặc "noun/verb"
        if isMergedPOSString(trimmed) {
            return nil
        }

        let clean = trimmed
            .lowercased()
            .replacingOccurrences(of: ".", with: "")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")

        switch clean {
        case "noun", "n", "danh từ", "danh tu":
            return "Danh từ"
        case "verb", "v", "động từ", "dong tu":
            return "Động từ"
        case "adjective", "adj", "tính từ", "tinh tu":
            return "Tính từ"
        case "adverb", "adv", "trạng từ", "trang tu", "phó từ":
            return "Trạng từ"
        case "pronoun", "pron", "đại từ", "dai tu":
            return "Đại từ"
        case "preposition", "prep", "giới từ", "gioi tu":
            return "Giới từ"
        case "conjunction", "conj", "liên từ", "lien tu":
            return "Liên từ"
        case "determiner", "det", "từ hạn định", "tu han dinh":
            return "Từ hạn định"
        case "interjection", "interj", "int", "thán từ", "than tu":
            return "Thán từ"
        case "article", "art", "mạo từ", "mao tu":
            return "Mạo từ"
        case "numeral", "number", "num", "số từ", "so tu":
            return "Số từ"
        case "particle", "part", "tiểu từ", "tieu tu":
            return "Tiểu từ"
        case "auxiliary verb", "aux", "auxiliary", "trợ động từ":
            return "Trợ động từ"
        case "modal verb", "modal", "động từ khuyết thiếu":
            return "Động từ khuyết thiếu"
        case "noun phrase", "np", "cụm danh từ", "cum danh tu":
            return "Cụm danh từ"
        case "verb phrase", "phrasal verb", "vp", "cụm động từ", "cum dong tu":
            return "Cụm động từ"
        case "adjective phrase", "adjp", "cụm tính từ", "cum tinh tu":
            return "Cụm tính từ"
        case "adverb phrase", "advp", "cụm trạng từ", "cum trang tu":
            return "Cụm trạng từ"
        case "prepositional phrase", "pp", "cụm giới từ", "cum gioi tu":
            return "Cụm giới từ"
        case "idiom", "thành ngữ", "thanh ngu":
            return "Thành ngữ"
        case "collocation", "cụm kết hợp từ":
            return "Cụm kết hợp từ"
        case "phrase", "cụm từ", "cum tu":
            return "Cụm từ"
        default:
            return nil
        }
    }

    public static func isMergedPOSString(_ raw: String) -> Bool {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard lower.contains("/") || lower.contains("&") || lower.contains(",") || lower.contains(" và ") else {
            return false
        }
        let separators = CharacterSet(charactersIn: "/&,")
        let parts = lower.components(separatedBy: separators)
            .flatMap { $0.components(separatedBy: " và ") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var recognizedFamilies = Set<String>()
        for part in parts {
            let token = part.replacingOccurrences(of: ".", with: "")
            switch token {
            case "noun", "n", "danh từ", "verb", "v", "động từ",
                 "adjective", "adj", "tính từ", "adverb", "adv", "trạng từ",
                 "pronoun", "pron", "đại từ", "preposition", "prep", "giới từ",
                 "conjunction", "conj", "liên từ", "determiner", "det", "từ hạn định",
                 "interjection", "interj", "thán từ":
                recognizedFamilies.insert(token)
            default:
                break
            }
        }
        return recognizedFamilies.count >= 2
    }

    /// Định dạng chuỗi từ loại nhanh (giữ tương thích cho UI phụ; trả nguyên chuỗi tiếng Việt đầy đủ hoặc "" nếu rỗng).
    public static func formatPartOfSpeechForDisplay(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if let mapped = canonicalVietnamesePOS(from: trimmed) {
            return mapped
        }
        return trimmed
    }

    /// Trích xuất đặc điểm ngữ pháp CHỈ từ dữ liệu nguồn đã xác minh (`usagePattern` / `grammarPattern` / `partOfSpeech` phụ).
    /// Tuyệt đối không suy đoán từ mặt chữ của từ vựng.
    public static func extractVerifiedGrammaticalTraits(
        partOfSpeechRaw: String,
        usagePattern: String?
    ) -> [String] {
        let combined = [usagePattern ?? "", partOfSpeechRaw]
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !combined.isEmpty else { return [] }

        var traits: [String] = []
        func appendTrait(_ trait: String) {
            if !traits.contains(trait) {
                traits.append(trait)
            }
        }

        // Phải kiểm tra "không đếm được" trước "đếm được"
        if combined.contains("không đếm được") || combined.contains("uncountable") || combined.contains("[u]") {
            appendTrait("không đếm được")
        } else if combined.contains("đếm được") || combined.contains("[c]") || combined.range(of: #"\bcountable\b"#, options: .regularExpression) != nil {
            appendTrait("đếm được")
        }

        if combined.contains("thường số ít") || combined.contains("usually singular") {
            appendTrait("thường số ít")
        } else if combined.contains("số nhiều") || combined.contains("[plural]") || combined.range(of: #"\bplural\b"#, options: .regularExpression) != nil {
            appendTrait("số nhiều")
        }

        if combined.contains("nội động từ") || combined.contains("intransitive") || combined.contains("[i]") {
            appendTrait("nội động từ")
        }
        if combined.contains("ngoại động từ") || combined.contains("transitive") || combined.contains("[t]") {
            appendTrait("ngoại động từ")
        }
        if combined.contains("trợ động từ") || combined.contains("auxiliary verb") {
            appendTrait("trợ động từ")
        }
        if combined.contains("động từ khuyết thiếu") || combined.contains("modal verb") {
            appendTrait("động từ khuyết thiếu")
        }

        return traits
    }

    public static func resolvePartOfSpeech(for word: VocabularyWord) -> PartOfSpeechDescriptor {
        resolvePartOfSpeech(partOfSpeechRaw: word.partOfSpeech, usagePattern: word.effectiveUsagePattern)
    }

    public static func resolvePartOfSpeech(
        partOfSpeechRaw: String,
        usagePattern: String?
    ) -> PartOfSpeechDescriptor {
        let trimmed = partOfSpeechRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        let merged = isMergedPOSString(trimmed)
        let traits = extractVerifiedGrammaticalTraits(partOfSpeechRaw: trimmed, usagePattern: usagePattern)

        if let canonical = canonicalVietnamesePOS(from: trimmed) {
            return PartOfSpeechDescriptor(
                rawSource: trimmed,
                displayLabel: canonical,
                verifiedVietnameseName: canonical,
                verifiedGrammaticalTraits: traits,
                isVerified: true,
                isMergedAmbiguousPOS: false
            )
        }

        return PartOfSpeechDescriptor(
            rawSource: trimmed,
            displayLabel: PartOfSpeechDescriptor.missingPlaceholder,
            verifiedVietnameseName: "",
            verifiedGrammaticalTraits: merged ? [] : traits,
            isVerified: false,
            isMergedAmbiguousPOS: merged
        )
    }

    // MARK: - 2. Faithful Verified Pronunciation & Inflected Form Distinction (§3, §6)

    private static let allowedUppercaseIPAScalars: Set<UnicodeScalar> = Set(["A", "B", "G", "H", "I", "L", "N", "R", "Y", "Œ"].compactMap(\.unicodeScalars.first))

    public static func isMalformedIPAString(_ raw: String, term: String) -> Bool {
        let stripped = IPAFormatter.preserveSourceIPA(raw, includeSlashes: false)
        guard !stripped.isEmpty else { return true }
        // Không chấp nhận dấu câu thông thường hay chữ cái in hoa ASCII bị chèn nhầm vào IPA
        if stripped.contains("?") || stripped.contains("!") || stripped.contains(";") {
            return true
        }
        let asciiUpper = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        if stripped.unicodeScalars.contains(where: { asciiUpper.contains($0) && !allowedUppercaseIPAScalars.contains($0) }) {
            return true
        }
        // Không nhận dạng chuỗi rỗng nội dung kiểu "..." hoặc "—"
        let alphaLike = stripped.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        if alphaLike.isEmpty {
            return true
        }
        // Kiểm tra từ đơn 1 thành phần (không dấu cách, không gạch nối) bị lỗi 2 dấu trọng âm chính liền kiểu "/ˈəpˈɡɹeɪd/"
        let cleanTerm = term.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTerm.contains(" ") && !cleanTerm.contains("-") {
            let primaryCount = stripped.filter { $0 == "ˈ" }.count
            if primaryCount >= 2 {
                return true
            }
        }
        return false
    }

    public static func isPhraseConcatenationSource(_ source: String?) -> Bool {
        guard let src = source?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !src.isEmpty else {
            return false
        }
        return src.contains("phrase citation")
    }

    public static func resolvePronunciation(
        for word: VocabularyWord,
        overrideSentence: String? = nil
    ) -> PronunciationDescriptor {
        let exampleSentence = (overrideSentence?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? (overrideSentence ?? word.exampleSentence)
            : word.exampleSentence

        return resolvePronunciation(
            term: word.word,
            partOfSpeech: word.partOfSpeech,
            storedIPAUK: word.ipaUK,
            storedIPAUS: word.ipaUS,
            storedLegacyIPA: word.ipa,
            storedIPASource: word.ipaSource,
            isUserCustomized: word.isUserCustomized ?? false,
            exampleSentence: exampleSentence
        )
    }

    public static func resolvePronunciation(
        term: String,
        partOfSpeech: String,
        storedIPAUK: String?,
        storedIPAUS: String?,
        storedLegacyIPA: String,
        storedIPASource: String?,
        isUserCustomized: Bool,
        exampleSentence: String
    ) -> PronunciationDescriptor {
        let cleanTerm = term.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowerTerm = cleanTerm.lowercased()
        let posDescriptor = resolvePartOfSpeech(partOfSpeechRaw: partOfSpeech, usagePattern: nil)

        // Ưu tiên 1: Nếu người dùng tự chỉnh tay rõ ràng (không phải chuỗi trống / lỗi) -> tôn trọng phiên âm từng biến thể đã nhập, KHÔNG chép US<->UK.
        if isUserCustomized {
            let ukRaw = (storedIPAUK?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? storedIPAUK : nil
            let usRaw = (storedIPAUS?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? storedIPAUS : nil
            let usMalformed = usRaw.map { isMalformedIPAString($0, term: cleanTerm) } ?? false
            let ukMalformed = ukRaw.map { isMalformedIPAString($0, term: cleanTerm) } ?? false
            let preservedUS = (!usMalformed ? usRaw.map { IPAFormatter.preserveSourceIPA($0, includeSlashes: true) } : nil)
            let preservedUK = (!ukMalformed ? ukRaw.map { IPAFormatter.preserveSourceIPA($0, includeSlashes: true) } : nil)
            let usOk = (preservedUS?.isEmpty == false)
            let ukOk = (preservedUK?.isEmpty == false)
            let identical = usOk && ukOk && preservedUS == preservedUK
            let surface = detectInflectedSurfaceForm(baseTerm: cleanTerm, exampleSentence: exampleSentence)
            return PronunciationDescriptor(
                baseTerm: cleanTerm,
                usIPA: preservedUS,
                ukIPA: preservedUK,
                usSource: usOk ? (storedIPASource ?? "Người dùng tùy chỉnh") : nil,
                ukSource: ukOk ? (storedIPASource ?? "Người dùng tùy chỉnh") : nil,
                isUSVerified: usOk,
                isUKVerified: ukOk,
                unverifiedReason: (usOk || ukOk) ? nil : "Chưa có phiên âm đã xác minh.",
                isMalformedData: usMalformed || ukMalformed,
                areBothVerifiedAndIdentical: identical,
                inflectedFormInfo: surface
            )
        }

        // Ưu tiên 2: Kiểm tra catalog curated POS-aware trước (khử lỗi heteronym và 29 từ trọng âm kép)
        let curatedEntry = VerifiedIPALexicon.curatedLookupStrict(word: cleanTerm, partOfSpeech: partOfSpeech)
        let lexiconEntry = curatedEntry ?? VerifiedIPALexicon.lookup(word: cleanTerm, partOfSpeech: partOfSpeech)

        let rawSource = curatedEntry?.source ?? storedIPASource ?? lexiconEntry?.source
        let isMergedPOS = posDescriptor.isMergedAmbiguousPOS
        let isHeteronymWithoutPOS = heteronymTerms.contains(lowerTerm) && !posDescriptor.isVerified && curatedEntry == nil

        // Kiểm tra nguồnPhrase Citation (code == "p" ghép từng từ đơn — cấm coi là IPA cụm từ đã xác minh!)
        let hasCuratedPhraseOverride = (curatedEntry != nil)
        let isPhraseCitationFromStored = curatedEntry == nil && isPhraseConcatenationSource(storedIPASource)
        let isPhraseCitationFromLexicon = curatedEntry == nil && (lexiconEntry.map { isPhraseConcatenationSource($0.source) } ?? false)
        let isPhraseConcatenation = !hasCuratedPhraseOverride && (isPhraseCitationFromStored || isPhraseCitationFromLexicon)

        if isPhraseConcatenation {
            return PronunciationDescriptor(
                baseTerm: cleanTerm,
                usIPA: nil,
                ukIPA: nil,
                usSource: nil,
                ukSource: nil,
                isUSVerified: false,
                isUKVerified: false,
                unverifiedReason: "Cụm từ chưa có phiên âm toàn cụm đã xác minh (không ghép từng từ đơn).",
                isMalformedData: false,
                areBothVerifiedAndIdentical: false,
                inflectedFormInfo: detectInflectedSurfaceForm(baseTerm: cleanTerm, exampleSentence: exampleSentence)
            )
        }

        if isMergedPOS || isHeteronymWithoutPOS {
            return PronunciationDescriptor(
                baseTerm: cleanTerm,
                usIPA: nil,
                ukIPA: nil,
                usSource: nil,
                ukSource: nil,
                isUSVerified: false,
                isUKVerified: false,
                unverifiedReason: "Từ đồng hình khác âm chưa xác minh từ loại đơn nhất nên chưa thể chốt phiên âm.",
                isMalformedData: false,
                areBothVerifiedAndIdentical: false,
                inflectedFormInfo: detectInflectedSurfaceForm(baseTerm: cleanTerm, exampleSentence: exampleSentence)
            )
        }

        // Chọn ứng viên US và UK (curated ưu tiên hơn stored khi curated có bản chuẩn hóa)
        let rawUSCandidate: String? = {
            if let cUS = curatedEntry?.us.trimmingCharacters(in: .whitespacesAndNewlines), !cUS.isEmpty {
                return cUS
            }
            if let sUS = storedIPAUS?.trimmingCharacters(in: .whitespacesAndNewlines), !sUS.isEmpty {
                return sUS
            }
            if let lUS = lexiconEntry?.us.trimmingCharacters(in: .whitespacesAndNewlines), !lUS.isEmpty {
                return lUS
            }
            return nil
        }()

        let rawUKCandidate: String? = {
            if let cUK = curatedEntry?.uk.trimmingCharacters(in: .whitespacesAndNewlines), !cUK.isEmpty {
                return cUK
            }
            if let sUK = storedIPAUK?.trimmingCharacters(in: .whitespacesAndNewlines), !sUK.isEmpty {
                return sUK
            }
            if let lUK = lexiconEntry?.uk.trimmingCharacters(in: .whitespacesAndNewlines), !lUK.isEmpty {
                return lUK
            }
            return nil
        }()

        // Nếu chỉ có chuỗi `legacyIPA` mà chưa phân rõ biến thể UK hay US và cũng không nằm trong curated/lexicon:
        // Không giả định nó là cả US lẫn UK; chỉ gán đúng khi có nguồn xác minh rõ ràng.
        let cleanLegacy = storedLegacyIPA.trimmingCharacters(in: .whitespacesAndNewlines)
        let usMalformed = rawUSCandidate.map { isMalformedIPAString($0, term: cleanTerm) } ?? false
        let ukMalformed = rawUKCandidate.map { isMalformedIPAString($0, term: cleanTerm) } ?? false

        let preservedUS: String? = (!usMalformed ? rawUSCandidate.map { IPAFormatter.preserveSourceIPA($0, includeSlashes: true) } : nil)
        let preservedUK: String? = (!ukMalformed ? rawUKCandidate.map { IPAFormatter.preserveSourceIPA($0, includeSlashes: true) } : nil)

        // Từ chối những chuỗi dạng template "… " trừ khi nguồn là Curated Pattern có chú thích
        let usValid = (preservedUS?.isEmpty == false) && !(preservedUS?.contains("…") == true && !(rawSource?.contains("Curated") == true))
        let ukValid = (preservedUK?.isEmpty == false) && !(preservedUK?.contains("…") == true && !(rawSource?.contains("Curated") == true))

        // Bảo vệ tính toàn vẹn của chuỗi legacy không rõ nguồn/biến thể: không copy sang US hoặc UK.
        let identical = usValid && ukValid && preservedUS == preservedUK
        let legacyMalformed = !cleanLegacy.isEmpty && rawUSCandidate == nil && rawUKCandidate == nil && isMalformedIPAString(cleanLegacy, term: cleanTerm)

        let surface = detectInflectedSurfaceForm(baseTerm: cleanTerm, exampleSentence: exampleSentence)
        return PronunciationDescriptor(
            baseTerm: cleanTerm,
            usIPA: usValid ? preservedUS : nil,
            ukIPA: ukValid ? preservedUK : nil,
            usSource: usValid ? rawSource : nil,
            ukSource: ukValid ? rawSource : nil,
            isUSVerified: usValid,
            isUKVerified: ukValid,
            unverifiedReason: (!usValid && !ukValid && !cleanLegacy.isEmpty)
                ? "Chuỗi phiên âm cũ chưa tách rõ biến thể Anh–Mỹ (US) / Anh–Anh (UK) đã xác minh."
                : nil,
            isMalformedData: usMalformed || ukMalformed || legacyMalformed,
            areBothVerifiedAndIdentical: identical,
            inflectedFormInfo: surface
        )
    }

    // MARK: - 3. Phát hiện dạng chia xuất hiện trong câu ví dụ (§3)

    public static func detectInflectedSurfaceForm(
        baseTerm: String,
        exampleSentence: String
    ) -> InflectedSurfaceFormInfo? {
        let cleanBase = baseTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSentence = exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanBase.isEmpty, !cleanSentence.isEmpty else { return nil }
        // Chỉ kiểm tra từ đơn hoặc từ ghép 1 cụm không chứa placeholder
        guard !cleanBase.contains(" ") else { return nil }

        let tokens = cleanSentence
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return nil }

        let baseLower = cleanBase.lowercased()
        // Nếu câu ví dụ đã chứa đúng nguyên dạng từ gốc -> không cần cảnh báo dạng chia
        if tokens.contains(where: { $0.lowercased() == baseLower }) {
            return nil
        }

        // Tìm token là biến thể chia dạng của `baseLower`
        let matchedSurface = tokens.first { token in
            let tokLow = token.lowercased()
            if irregularBaseBySurface[tokLow] == baseLower {
                return true
            }
            // Kiểm tra các biến thể hậu tố thường gặp: -s, -es, -ies, -ed, -ied, -ing, -d, -er, -est
            guard tokLow != baseLower else { return false }
            if tokLow == baseLower + "s" || tokLow == baseLower + "es" || tokLow == baseLower + "ed" || tokLow == baseLower + "d" || tokLow == baseLower + "ing" || tokLow == baseLower + "er" || tokLow == baseLower + "est" {
                return true
            }
            if baseLower.hasSuffix("y") && baseLower.count >= 3 {
                let stem = String(baseLower.dropLast())
                if tokLow == stem + "ies" || tokLow == stem + "ied" || tokLow == stem + "ier" || tokLow == stem + "iest" {
                    return true
                }
            }
            if baseLower.hasSuffix("e") && baseLower.count >= 3 {
                let stem = String(baseLower.dropLast())
                if tokLow == stem + "ing" || tokLow == stem + "ed" {
                    return true
                }
            }
            // Nhân đôi phụ âm cuối (như plan -> planned / planning, stop -> stopped)
            if baseLower.count >= 3, let lastChar = baseLower.last {
                let doubled = baseLower + String(lastChar)
                if tokLow == doubled + "ed" || tokLow == doubled + "ing" || tokLow == doubled + "er" || tokLow == doubled + "est" {
                    return true
                }
            }
            return false
        }

        guard let surface = matchedSurface else { return nil }
        let surfaceEntry = VerifiedIPALexicon.lookup(word: surface.lowercased(), partOfSpeech: nil)
        let verifiedUS: String? = (surfaceEntry.flatMap { entry in
            guard !isPhraseConcatenationSource(entry.source), !entry.us.isEmpty else { return nil }
            return IPAFormatter.preserveSourceIPA(entry.us, includeSlashes: true)
        })
        let verifiedUK: String? = (surfaceEntry.flatMap { entry in
            guard !isPhraseConcatenationSource(entry.source), !entry.uk.isEmpty else { return nil }
            return IPAFormatter.preserveSourceIPA(entry.uk, includeSlashes: true)
        })

        var note = "Trong câu ví dụ, từ xuất hiện ở dạng chia \"\(surface)\" (khác từ gốc \"\(cleanBase)\"); phiên âm phía trên là của từ gốc."
        if verifiedUS != nil || verifiedUK != nil {
            var variantParts: [String] = []
            if let verifiedUS { variantParts.append("US \(verifiedUS)") }
            if let verifiedUK { variantParts.append("UK \(verifiedUK)") }
            note = "Dạng trong câu ví dụ là \"\(surface)\" (\(variantParts.joined(separator: " · "))), khác dạng chia với từ gốc \"\(cleanBase)\"."
        }

        return InflectedSurfaceFormInfo(
            baseTerm: cleanBase,
            surfaceFormInExample: surface,
            explanationNote: note,
            verifiedUSIPA: verifiedUS,
            verifiedUKIPA: verifiedUK
        )
    }

    // MARK: - 4. Tách các cách dùng / từ loại khác đã xác minh (§2)

    @MainActor
    public static func verifiedAlternativeSenses(for word: VocabularyWord) -> [VerifiedAlternativeSenseItem] {
        let builtIn = SampleVocabularySeeder.builtInSenses(for: word.word)
        guard !builtIn.isEmpty else { return [] }

        let primaryMeaningLower = word.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let primaryPOS = resolvePartOfSpeech(for: word).verifiedVietnameseName
        var items: [VerifiedAlternativeSenseItem] = []

        for (idx, sense) in builtIn.enumerated() {
            let posDesc = resolvePartOfSpeech(partOfSpeechRaw: sense.partOfSpeech, usagePattern: sense.grammarPattern)
            let senseMeaningLower = sense.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

            // Loại trừ đúng nghĩa & từ loại đang hiển thị ở mục chính
            let samePOS = posDesc.verifiedVietnameseName == primaryPOS && !primaryPOS.isEmpty
            let sameMeaning = !primaryMeaningLower.isEmpty && (
                senseMeaningLower == primaryMeaningLower
                    || senseMeaningLower.contains(primaryMeaningLower)
                    || primaryMeaningLower.contains(senseMeaningLower)
            )
            if samePOS && sameMeaning {
                continue
            }

            let pron = resolvePronunciation(
                term: word.word,
                partOfSpeech: sense.partOfSpeech,
                storedIPAUK: nil,
                storedIPAUS: nil,
                storedLegacyIPA: sense.ipa,
                storedIPASource: "BuiltIn Curated Lexicon (UK/US)",
                isUserCustomized: false,
                exampleSentence: sense.exampleSentence
            )

            items.append(
                VerifiedAlternativeSenseItem(
                    id: sense.senseIdentifier ?? "\(word.word.lowercased()).alt.\(idx)",
                    partOfSpeechLabel: posDesc.displayLabel,
                    grammaticalTraits: posDesc.verifiedGrammaticalTraits,
                    vietnameseMeaning: sense.vietnameseMeaning,
                    explanation: sense.explanation,
                    exampleSentence: sense.exampleSentence,
                    exampleTranslation: sense.exampleTranslation,
                    usIPA: pron.usIPA,
                    ukIPA: pron.ukIPA
                )
            )
        }
        return items
    }
}

// MARK: - V56.0 Pre-Lesson Content Audit & 3-Tier Classification (§8)

public enum LexicalContentValidator {

    public static func auditWord(
        _ word: VocabularyWord,
        availableLanguageCodes: [String]? = nil
    ) -> LexicalContentAuditItemReport {
        auditEntry(
            term: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            partOfSpeech: word.partOfSpeech,
            usagePattern: word.effectiveUsagePattern,
            exampleSentence: word.exampleSentence,
            storedIPAUK: word.ipaUK,
            storedIPAUS: word.ipaUS,
            storedLegacyIPA: word.ipa,
            storedIPASource: word.ipaSource,
            isUserCustomized: word.isUserCustomized ?? false,
            availableLanguageCodes: availableLanguageCodes
        )
    }

    public static func auditEntry(
        term: String,
        vietnameseMeaning: String,
        partOfSpeech: String,
        usagePattern: String?,
        exampleSentence: String,
        storedIPAUK: String?,
        storedIPAUS: String?,
        storedLegacyIPA: String,
        storedIPASource: String?,
        isUserCustomized: Bool,
        availableLanguageCodes: [String]? = nil
    ) -> LexicalContentAuditItemReport {
        let cleanTerm = term.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanMeaning = vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanExample = exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines)

        let posDesc = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: partOfSpeech,
            usagePattern: usagePattern
        )
        let pronDesc = LexicalMetadataResolver.resolvePronunciation(
            term: cleanTerm,
            partOfSpeech: partOfSpeech,
            storedIPAUK: storedIPAUK,
            storedIPAUS: storedIPAUS,
            storedLegacyIPA: storedLegacyIPA,
            storedIPASource: storedIPASource,
            isUserCustomized: isUserCustomized,
            exampleSentence: cleanExample
        )

        let strictUS: Bool
        let strictUK: Bool
        if let codes = availableLanguageCodes {
            strictUS = AudioService.resolveStrictVoice(for: .us, availableLanguageCodes: codes) != nil
            strictUK = AudioService.resolveStrictVoice(for: .uk, availableLanguageCodes: codes) != nil
        } else {
            // Mặc định kiểm tra theo hệ thống voice hiện hành của AVSpeechSynthesizer
            strictUS = AudioService.resolveStrictVoice(for: .us, availableLanguageCodes: nil) != nil
            strictUK = AudioService.resolveStrictVoice(for: .uk, availableLanguageCodes: nil) != nil
        }

        var blockingIssues: [String] = []
        var reviewIssues: [String] = []

        if cleanTerm.isEmpty {
            blockingIssues.append("Thiếu từ hoặc cụm từ tiếng Anh.")
        }
        if cleanMeaning.isEmpty {
            blockingIssues.append("Thiếu nghĩa tiếng Việt của mục từ.")
        }
        if posDesc.isMergedAmbiguousPOS {
            blockingIssues.append("Từ loại đang bị gộp lẫn nhiều loại (\(posDesc.rawSource)) chưa tách theo nghĩa.")
        }
        if pronDesc.isMalformedData {
            blockingIssues.append("Chuỗi phiên âm IPA bị hỏng ký tự hoặc sai cấu trúc trọng âm.")
        }

        if !posDesc.isVerified && !posDesc.isMergedAmbiguousPOS {
            reviewIssues.append(PartOfSpeechDescriptor.missingPlaceholder)
        }
        if !pronDesc.isUSVerified {
            reviewIssues.append(pronDesc.unverifiedReason ?? PronunciationDescriptor.missingUSPlaceholder)
        }
        if !pronDesc.isUKVerified {
            reviewIssues.append(pronDesc.unverifiedReason ?? PronunciationDescriptor.missingUKPlaceholder)
        }
        if cleanExample.isEmpty {
            reviewIssues.append("Thiếu câu ví dụ tiếng Anh.")
        }
        if let surface = pronDesc.inflectedFormInfo {
            reviewIssues.append(surface.explanationNote)
        }
        if !strictUS {
            reviewIssues.append("Thiết bị chưa có giọng đọc Anh–Mỹ (en-US).")
        }
        if !strictUK {
            reviewIssues.append("Thiết bị chưa có giọng đọc Anh–Anh (en-GB).")
        }

        let tier: LexicalValidationTier
        if !blockingIssues.isEmpty {
            tier = .blockingError
        } else if !reviewIssues.isEmpty {
            tier = .needsReview
        } else {
            tier = .passedChecks
        }

        return LexicalContentAuditItemReport(
            term: cleanTerm,
            tier: tier,
            posDescriptor: posDesc,
            pronunciationDescriptor: pronDesc,
            hasUSAudio: strictUS,
            hasUKAudio: strictUK,
            issues: blockingIssues + reviewIssues
        )
    }

    /// Tổng hợp kiểm toán hàng loạt cho danh sách từ đang có trong SwiftData hoặc CSV.
    public static func summarizeAudit(
        reports: [LexicalContentAuditItemReport],
        sourceStrings: [String?] = []
    ) -> LexicalDatasetAuditSummary {
        var summary = LexicalDatasetAuditSummary()
        summary.totalAuditedCount = reports.count
        for (idx, r) in reports.enumerated() {
            switch r.tier {
            case .passedChecks: summary.passedChecksCount += 1
            case .needsReview: summary.needsReviewCount += 1
            case .blockingError: summary.blockingErrorCount += 1
            }
            if !r.posDescriptor.isVerified { summary.missingVerifiedPOSCount += 1 }
            if !r.pronunciationDescriptor.isUSVerified { summary.missingVerifiedUSIPACount += 1 }
            if !r.pronunciationDescriptor.isUKVerified { summary.missingVerifiedUKIPACount += 1 }
            if r.hasUSAudio || r.hasUKAudio { summary.withAnyVerifiedAudioCount += 1 }
            if r.hasUSAudio && r.hasUKAudio { summary.withStrictBothAudioCount += 1 }

            let src = idx < sourceStrings.count ? sourceStrings[idx] : (r.pronunciationDescriptor.usSource ?? r.pronunciationDescriptor.ukSource)
            let isPhraseConcat = LexicalMetadataResolver.isPhraseConcatenationSource(src)
                || (!r.pronunciationDescriptor.hasAnyVerifiedIPA && r.term.contains(" "))
            if isPhraseConcat && !r.pronunciationDescriptor.hasAnyVerifiedIPA {
                summary.phraseCitationUnverifiedCount += 1
            }
        }
        return summary
    }
}
