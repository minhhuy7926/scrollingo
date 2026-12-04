import Foundation

/// Một câu ví dụ trong Example Bank kèm siêu dữ liệu ngữ cảnh để xoay vòng chống học vẹt (§7).
public struct VocabularyExampleItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let wordID: UUID?
    public let senseID: String
    public let sentence: String
    public let vietnameseTranslation: String
    public let targetWord: String
    public let matchedSurfaceForm: String?
    public let acceptedWordForms: [String]
    public let difficulty: Int
    public let cefrLevel: String?
    public let topic: String
    public let collocation: String?
    public let grammarPattern: String?
    public let contextFingerprint: String
    public let audioReference: String?

    public var isFromCuratedBank: Bool
    public var sourceOrder: Int

    public init(
        exampleID: String,
        wordID: UUID? = nil,
        senseID: String,
        sentence: String,
        vietnameseTranslation: String = "",
        targetWord: String,
        matchedSurfaceForm: String? = nil,
        acceptedWordForms: [String] = [],
        difficulty: Int = 1,
        cefrLevel: String? = nil,
        topic: String = "",
        collocation: String? = nil,
        grammarPattern: String? = nil,
        contextFingerprint: String? = nil,
        audioReference: String? = nil,
        isFromCuratedBank: Bool = false,
        sourceOrder: Int = 0
    ) {
        self.id = exampleID
        self.wordID = wordID
        self.senseID = senseID
        self.sentence = sentence
        self.vietnameseTranslation = vietnameseTranslation
        self.targetWord = targetWord
        self.matchedSurfaceForm = matchedSurfaceForm
        self.acceptedWordForms = acceptedWordForms
        self.difficulty = difficulty
        self.cefrLevel = cefrLevel
        self.topic = topic
        self.collocation = collocation
        self.grammarPattern = grammarPattern
        self.contextFingerprint = contextFingerprint ?? ContextSelector.contextFingerprint(for: sentence)
        self.audioReference = audioReference
        self.isFromCuratedBank = isFromCuratedBank
        self.sourceOrder = sourceOrder
    }

    public var hasSingleUnambiguousClozeBlank: Bool {
        guard let matchedSurfaceForm, !matchedSurfaceForm.isEmpty else { return false }
        return ContextSelector.generateSingleClozeSentence(sentence: sentence, surfaceForm: matchedSurfaceForm) != nil
    }
}

/// Mục đích sử dụng câu ví dụ để áp dụng luật không lặp giữa Làm quen → Active Recall → Retry → Shield Quiz (§7).
public enum ContextSelectionPurpose: String, Sendable {
    case familiarization
    case recognitionCloze
    case listeningSentence
    case activeRecall
    case retryRecall
    case shieldUnlock
}

/// Lịch sử ngữ cảnh trong một phiên học nhằm ngăn trùng câu giữa các bước và giữa nhiều Collection.
public final class SessionContextHistory: @unchecked Sendable {
    public private(set) var introExampleByWordID: [UUID: (exampleID: String, fingerprint: String)] = [:]
    public private(set) var usedFingerprintsInSession: Set<String> = []
    public private(set) var usedExampleIDsInSession: Set<String> = []
    public private(set) var usedFingerprintsByWordID: [UUID: Set<String>] = [:]
    public private(set) var lastTopicByWordID: [UUID: String] = [:]
    public private(set) var lastSelectedSentence: String?

    public init() {}

    public func record(
        wordID: UUID,
        example: VocabularyExampleItem,
        isIntro: Bool
    ) {
        usedFingerprintsInSession.insert(example.contextFingerprint)
        usedExampleIDsInSession.insert(example.id)
        usedFingerprintsByWordID[wordID, default: []].insert(example.contextFingerprint)
        if !example.topic.isEmpty {
            lastTopicByWordID[wordID] = example.topic
        }
        lastSelectedSentence = example.sentence
        if isIntro {
            introExampleByWordID[wordID] = (example.id, example.contextFingerprint)
        }
    }
}

/// Bộ tạo ngân hàng ví dụ đa ngữ cảnh (offline) & xoay vòng ngữ cảnh thông minh (§7 Dynamic Context Learning).
public enum ContextSelector {
    /// Tạo dấu vân tay ổn định dựa trên nội dung câu đã chuẩn hóa (không đổi dù chuyển thành câu cloze).
    public static func contextFingerprint(for rawSentence: String) -> String {
        let stripped = rawSentence
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9\\s]", with: " ", options: .regularExpression)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        guard !stripped.isEmpty else { return "empty" }

        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in stripped.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(format: "%016llx", hash)
    }

    /// Tổng hợp toàn bộ Example Bank hợp lệ cho một `VocabularyWord` (dữ liệu của từ + CuratedExampleBank đa tình huống).
    public static func exampleBank(for word: VocabularyWord) -> [VocabularyExampleItem] {
        let cleanTerm = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
        let senseKey = word.effectiveSenseKey
        let topicLabel = word.topics.first?.displayTitle ?? "General"
        let cefr = word.cefrLevel
        let candidatesForms = candidateSurfaceForms(for: word)

        var rawEntries: [(sentence: String, translation: String, topic: String, diff: Int, isCurated: Bool)] = []
        var seenFingerprints = Set<String>()

        func appendEntry(sentence: String, translation: String, topic: String, difficulty: Int, isCurated: Bool) {
            let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let fp = contextFingerprint(for: trimmed)
            guard seenFingerprints.insert(fp).inserted else { return }
            let resolvedTrans = translation.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalTrans = resolvedTrans.isEmpty
                ? (word.resolvedTranslation(forExampleSentence: trimmed) ?? "")
                : resolvedTrans
            rawEntries.append((trimmed, finalTrans, topic, difficulty, isCurated))
        }

        // 1. Câu ví dụ trực tiếp trên từ (primary + additional + writing)
        if !word.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            appendEntry(
                sentence: word.exampleSentence,
                translation: word.exampleTranslation,
                topic: topicLabel,
                difficulty: 1,
                isCurated: false
            )
        }
        if let extraRaw = word.additionalExamplesRaw, !extraRaw.isEmpty {
            for entry in extraRaw.components(separatedBy: "|") {
                let parsed = VocabularyWord.parsePairedExample(entry)
                if !parsed.sentence.isEmpty {
                    appendEntry(
                        sentence: parsed.sentence,
                        translation: parsed.translation ?? "",
                        topic: topicLabel,
                        difficulty: 2,
                        isCurated: false
                    )
                }
            }
        }
        if let writingSent = word.writingExampleSentence, !writingSent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            appendEntry(
                sentence: writingSent,
                translation: word.writingExampleTranslation ?? "",
                topic: "Academic",
                difficulty: 3,
                isCurated: false
            )
        }

        // 2. Bổ sung câu đa ngữ cảnh kiểm chứng từ CuratedExampleBank (offline) theo sense / term+POS
        for curated in CuratedExampleBank.examples(forWord: cleanTerm, partOfSpeech: word.partOfSpeech, meaning: word.vietnameseMeaning) {
            appendEntry(
                sentence: curated.sentence,
                translation: curated.translation,
                topic: curated.topic,
                difficulty: curated.difficulty,
                isCurated: true
            )
        }

        // 3. Nếu word có contextualClozeSentence tùy biến mà chưa trùng bất kỳ câu nào
        if let customCloze = word.contextualClozeSentence?.trimmingCharacters(in: .whitespacesAndNewlines),
           !customCloze.isEmpty {
            let fill = (word.contextualClozeAnswer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
                $0.isEmpty ? nil : $0
            } ?? cleanTerm
            let filled = QuizEngine.completedClozeSentence(from: customCloze, filledWith: fill)
            appendEntry(
                sentence: filled,
                translation: word.resolvedTranslation(forExampleSentence: filled) ?? "",
                topic: topicLabel,
                difficulty: 2,
                isCurated: false
            )
        }

        var items: [VocabularyExampleItem] = []
        items.reserveCapacity(rawEntries.count)
        for (idx, raw) in rawEntries.enumerated() {
            let fp = contextFingerprint(for: raw.sentence)
            let exID = "\(senseKey)#\(fp.prefix(10))"
            let singleMatch = findSingleClozeTarget(in: raw.sentence, candidateForms: candidatesForms)
            items.append(
                VocabularyExampleItem(
                    exampleID: exID,
                    wordID: word.id,
                    senseID: senseKey,
                    sentence: raw.sentence,
                    vietnameseTranslation: raw.translation,
                    targetWord: cleanTerm,
                    matchedSurfaceForm: singleMatch,
                    acceptedWordForms: candidatesForms,
                    difficulty: raw.diff,
                    cefrLevel: cefr,
                    topic: raw.topic,
                    collocation: word.collocations.first,
                    grammarPattern: word.effectiveUsagePattern,
                    contextFingerprint: fp,
                    isFromCuratedBank: raw.isCurated,
                    sourceOrder: idx
                )
            )
        }
        return items
    }

    /// Chọn câu ví dụ tối ưu theo 8 quy tắc bắt buộc của Context Rotation Engine (§7).
    public static func selectExample(
        for word: VocabularyWord,
        purpose: ContextSelectionPurpose,
        sessionHistory: SessionContextHistory? = nil,
        excludingFingerprints: Set<String> = [],
        requireSingleCloze: Bool = false
    ) -> VocabularyExampleItem? {
        let bank = exampleBank(for: word)
        guard !bank.isEmpty else { return nil }

        let pool = requireSingleCloze ? bank.filter(\.hasSingleUnambiguousClozeBlank) : bank
        guard !pool.isEmpty else { return nil }

        let usageLookup: [String: Date] = Dictionary(
            word.recentExampleUsages.map { ($0.exampleID, $0.usedAt) },
            uniquingKeysWith: { max($0, $1) }
        )

        var blockedFingerprints = excludingFingerprints
        if let history = sessionHistory {
            if let intro = history.introExampleByWordID[word.id], purpose != .familiarization {
                blockedFingerprints.insert(intro.fingerprint)
            }
            if purpose != .familiarization {
                blockedFingerprints.formUnion(history.usedFingerprintsInSession)
            }
            if let wordUsed = history.usedFingerprintsByWordID[word.id] {
                blockedFingerprints.formUnion(wordUsed)
            }
        }

        // Quy tắc 1 & 2 & 3 & 6: Lọc các ứng viên chưa bị cấm trong phiên và tránh câu gần giống câu trước
        let freshCandidates = pool.filter { !blockedFingerprints.contains($0.contextFingerprint) }

        if freshCandidates.isEmpty {
            // Hết câu mới hoàn toàn cho phiên/retry -> với activeRecall/retry/shieldUnlock trả về nil để fallback sang recallTyping!
            if purpose == .activeRecall || purpose == .retryRecall || purpose == .shieldUnlock {
                return nil
            }
        }

        let candidatesToRank = freshCandidates.isEmpty ? pool : freshCandidates
        let lastSentence = sessionHistory?.lastSelectedSentence
        let lastTopic = sessionHistory?.lastTopicByWordID[word.id]

        let scored = candidatesToRank.sorted { lhs, rhs in
            // Nếu là Shield Unlock Quiz, đẩy câu mới nhất vừa dùng xuống cuối
            let lhsUsedAt = usageLookup[lhs.id] ?? .distantPast
            let rhsUsedAt = usageLookup[rhs.id] ?? .distantPast
            let lhsUnseen = (lhsUsedAt == .distantPast)
            let rhsUnseen = (rhsUsedAt == .distantPast)

            // Quy tắc 5: ưu tiên câu chưa từng xuất hiện hoặc lâu chưa xuất hiện
            if purpose != .familiarization {
                if lhsUnseen != rhsUnseen {
                    return lhsUnseen && !rhsUnseen
                }
                if lhsUsedAt != rhsUsedAt {
                    return lhsUsedAt < rhsUsedAt
                }
            }

            // Quy tắc 6: tránh cấu trúc gần giống câu vừa hiển thị và tránh lặp topic liền kề
            if let lastSentence {
                let lhsSim = jaccardSimilarity(lhs.sentence, lastSentence) >= 0.65
                let rhsSim = jaccardSimilarity(rhs.sentence, lastSentence) >= 0.65
                if lhsSim != rhsSim {
                    return !lhsSim && rhsSim
                }
            }
            if let lastTopic, !lastTopic.isEmpty {
                let lhsDiffTopic = lhs.topic != lastTopic
                let rhsDiffTopic = rhs.topic != lastTopic
                if lhsDiffTopic != rhsDiffTopic {
                    return lhsDiffTopic && !rhsDiffTopic
                }
            }

            // Với familiarization ưu tiên câu nguồn chính (sourceOrder = 0); với activeRecall ưu tiên câu khác sourceOrder 0 trước
            if purpose == .familiarization {
                return lhs.sourceOrder < rhs.sourceOrder
            } else {
                let lhsIsIntroDefault = (lhs.sourceOrder == 0)
                let rhsIsIntroDefault = (rhs.sourceOrder == 0)
                if lhsIsIntroDefault != rhsIsIntroDefault {
                    return !lhsIsIntroDefault && rhsIsIntroDefault
                }
                // Ưu tiên độ khó phù hợp bậc trí nhớ & kỹ năng Dùng ngữ cảnh (Mastered/Solid ưu tiên câu khó hơn nếu có)
                let highContextSkill = (word.skillProfile.contextUsage.score ?? 0) >= 80
                if word.memoryLevel == .solid || word.memoryLevel == .mastered || highContextSkill {
                    if lhs.difficulty != rhs.difficulty {
                        return lhs.difficulty > rhs.difficulty
                    }
                }
                return lhs.sourceOrder < rhs.sourceOrder
            }
        }

        return scored.first
    }

    // MARK: - Surface Forms & Cloze Matching

    public static func candidateSurfaceForms(for word: VocabularyWord) -> [String] {
        var seen = Set<String>()
        var result: [String] = []

        func addForm(_ raw: String) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let low = trimmed.lowercased()
            if seen.insert(low).inserted {
                result.append(trimmed)
            }
        }

        addForm(word.word)
        if let clozeAns = word.contextualClozeAnswer {
            addForm(clozeAns)
        }
        for acc in word.acceptedAnswers {
            addForm(acc)
        }

        // Biến thể chuẩn từ EnglishWordFormEngine
        for entry in EnglishWordFormEngine.forms(for: word) {
            for splitPart in entry.formText.components(separatedBy: "/") {
                addForm(splitPart)
            }
        }

        // Thêm chia thì ngôi 3 số ít (-s/-es) cho động từ và cụm động từ (VD: "opt for" -> "opts for", "opted for")
        let cleanBase = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
        let posLow = word.partOfSpeech.lowercased()
        let baseTokens = cleanBase.split(separator: " ").map(String.init)
        if posLow.contains("verb") || posLow.contains("động từ"), let head = baseTokens.first {
            let tail = baseTokens.dropFirst().joined(separator: " ")
            let suffixTail = tail.isEmpty ? "" : " \(tail)"
            let thirdPersonHead: String = {
                let low = head.lowercased()
                if low.hasSuffix("s") || low.hasSuffix("x") || low.hasSuffix("z") || low.hasSuffix("ch") || low.hasSuffix("sh") || low.hasSuffix("o") {
                    return head + "es"
                }
                if low.hasSuffix("y"), low.count >= 2 {
                    let prev = low[low.index(low.endIndex, offsetBy: -2)]
                    if !"aeiou".contains(prev) {
                        return String(head.dropLast()) + "ies"
                    }
                }
                return head + "s"
            }()
            addForm(thirdPersonHead + suffixTail)
        }

        // Biến thể chính tả UK/US phổ biến (prioritise/prioritize, urbanise/urbanize, level off/levelled off...)
        for existing in Array(result) {
            let usVariant = AnswerEvaluator.normalizeUKUSSpelling(existing)
            addForm(usVariant)
            if existing.lowercased().hasSuffix("ize") {
                addForm(String(existing.dropLast(3)) + "ise")
            } else if existing.lowercased().hasSuffix("ization") {
                addForm(String(existing.dropLast(7)) + "isation")
            } else if existing.lowercased().hasSuffix("ized") {
                addForm(String(existing.dropLast(4)) + "ised")
            }
            if existing.lowercased().contains("leveled") {
                addForm(existing.replacingOccurrences(of: "leveled", with: "levelled", options: .caseInsensitive))
            }
            if existing.lowercased().contains("signaling") {
                addForm(existing.replacingOccurrences(of: "signaling", with: "signalling", options: .caseInsensitive))
            }
        }

        // Ưu tiên khớp cụm dài hơn trước để tránh match nửa cụm
        return result.sorted { $0.count > $1.count }
    }

    public static func findSingleClozeTarget(in sentence: String, candidateForms: [String]) -> String? {
        for form in candidateForms {
            if generateSingleClozeSentence(sentence: sentence, surfaceForm: form) != nil {
                return form
            }
        }
        return nil
    }

    /// Chỉ tạo câu cloze khi từ/biến thể xuất hiện ĐÚNG 1 lần nguyên vẹn trong câu (không mập mờ 2 chỗ trống).
    public static func generateSingleClozeSentence(sentence: String, surfaceForm: String) -> String? {
        let trimmedSent = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedForm = surfaceForm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSent.isEmpty, !trimmedForm.isEmpty else { return nil }

        let pattern = "(?<![A-Za-z0-9])" + NSRegularExpression.escapedPattern(for: trimmedForm) + "(?![A-Za-z0-9])"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }
        let range = NSRange(trimmedSent.startIndex..., in: trimmedSent)
        let matches = regex.matches(in: trimmedSent, options: [], range: range)
        guard matches.count == 1, let match = matches.first, let swiftRange = Range(match.range, in: trimmedSent) else {
            return nil
        }
        return trimmedSent.replacingCharacters(in: swiftRange, with: "[ ______ ]")
    }

    /// Độ tương đồng Jaccard theo tập từ để phát hiện 2 câu gần như trùng lặp cấu trúc.
    public static func jaccardSimilarity(_ lhs: String, _ rhs: String) -> Double {
        let stopWords: Set<String> = ["a", "an", "the", "is", "are", "was", "were", "to", "of", "in", "on", "for", "and"]
        func tokens(_ s: String) -> Set<String> {
            let parts = s.lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { $0.count > 1 && !stopWords.contains($0) }
            return Set(parts)
        }
        let a = tokens(lhs)
        let b = tokens(rhs)
        guard !a.isEmpty || !b.isEmpty else { return 0 }
        let intersection = a.intersection(b).count
        let union = a.union(b).count
        return union > 0 ? Double(intersection) / Double(union) : 0
    }
}

/// Kho câu ví dụ đa tình huống kiểm chứng offline cho toàn bộ từ mẫu, bộ khám phá và các cụm trọng điểm (§7).
public enum CuratedExampleBank {
    public struct Entry: Sendable, Equatable {
        public let sentence: String
        public let translation: String
        public let topic: String
        public let difficulty: Int
    }

    public static func examples(
        forWord rawWord: String,
        partOfSpeech rawPOS: String,
        meaning rawMeaning: String = ""
    ) -> [Entry] {
        let term = rawWord.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let posLow = rawPOS.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let meaningLow = rawMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        var combined: [Entry] = []

        // Xử lý từ đa nghĩa rõ ràng (book verb vs noun, bank river vs money, appointment, design, bill, share, address, yield, shift)
        if term == "book" && (posLow.contains("verb") || posLow.contains("động từ") || meaningLow.contains("đặt")) {
            combined.append(contentsOf: entriesByKey["book|verb"] ?? [])
        } else if term == "bank" && (meaningLow.contains("sông") || meaningLow.contains("bờ")) {
            combined.append(contentsOf: entriesByKey["bank|river"] ?? [])
        } else if term != "bank", let byExact = entriesByKey[term] {
            combined.append(contentsOf: byExact)
        }

        combined.append(contentsOf: ExtendedExampleBank.examples(forWord: rawWord, partOfSpeech: rawPOS, meaning: rawMeaning))

        var seenFingerprints = Set<String>()
        var deduped: [Entry] = []
        deduped.reserveCapacity(combined.count)
        for entry in combined {
            let fp = ContextSelector.contextFingerprint(for: entry.sentence)
            if seenFingerprints.insert(fp).inserted {
                deduped.append(entry)
            }
        }
        return deduped
    }

    public static let entriesByKey: [String: [Entry]] = [
        "car": [
            Entry(sentence: "We rented an electric car for our weekend trip along the coast.", translation: "Chúng tôi thuê một chiếc ô tô điện cho chuyến đi cuối tuần dọc bờ biển.", topic: "Travel", difficulty: 1),
            Entry(sentence: "Heavy traffic makes driving a car downtown stressful during rush hour.", translation: "Giao thông đông đúc khiến việc lái ô tô vào trung tâm rất căng thẳng giờ cao điểm.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "She parked her car near the station before catching the express train.", translation: "Cô ấy đỗ ô tô gần nhà ga trước khi bắt chuyến tàu nhanh.", topic: "Transport", difficulty: 2)
        ],
        "house": [
            Entry(sentence: "My grandparents built a wooden house overlooking the quiet valley.", translation: "Ông bà tôi đã xây một ngôi nhà gỗ nhìn ra thung lũng yên tĩnh.", topic: "Daily Life", difficulty: 1),
            Entry(sentence: "Installing solar panels lowered the electricity bill for the whole house.", translation: "Lắp đặt pin mặt trời giúp giảm hóa đơn tiền điện cho cả ngôi nhà.", topic: "Energy", difficulty: 2),
            Entry(sentence: "They spent Sunday afternoon painting the front door of their house.", translation: "Họ dành chiều Chủ nhật để sơn lại cửa chính ngôi nhà của mình.", topic: "Daily Life", difficulty: 2)
        ],
        "apple": [
            Entry(sentence: "She packed a crisp green apple and some almonds for her afternoon snack.", translation: "Cô ấy mang theo một quả táo xanh giòn và ít hạnh nhân cho bữa xế.", topic: "Health", difficulty: 1),
            Entry(sentence: "Local farmers harvest hundreds of baskets of sweet apples every autumn.", translation: "Nông dân địa phương thu hoạch hàng trăm giỏ táo ngọt mỗi độ thu về.", topic: "Agriculture", difficulty: 2),
            Entry(sentence: "The bakery uses fresh apples and cinnamon to make warm tarts.", translation: "Tiệm bánh dùng táo tươi và quế để làm những chiếc bánh nướng ấm nóng.", topic: "Daily Life", difficulty: 2)
        ],
        "water": [
            Entry(sentence: "Athletes carry reusable bottles to drink cold water between training drills.", translation: "Vận động viên mang bình tái sử dụng để uống nước mát giữa các bài tập.", topic: "Sport", difficulty: 1),
            Entry(sentence: "Engineers tested the river water to confirm it was safe for farming.", translation: "Kỹ sư kiểm tra nước sông để xác nhận đủ an toàn cho canh tác.", topic: "Environment", difficulty: 2),
            Entry(sentence: "Turn off the tap while brushing your teeth to conserve clean water.", translation: "Hãy khóa vòi khi đánh răng để tiết kiệm nước sạch.", topic: "Environment", difficulty: 2)
        ],
        "book": [
            Entry(sentence: "I borrowed a fascinating history book from the neighbourhood library yesterday.", translation: "Hôm qua tôi mượn được một quyển sách lịch sử rất hay từ thư viện khu phố.", topic: "Education", difficulty: 1),
            Entry(sentence: "Her desk was stacked with reference books for the final exam.", translation: "Bàn học của cô ấy chất đầy sách tham khảo cho kỳ thi cuối kỳ.", topic: "Education", difficulty: 2),
            Entry(sentence: "Reading a calm book before bed helps me fall asleep faster.", translation: "Đọc một quyển sách nhẹ nhàng trước khi ngủ giúp tôi dễ ngủ hơn.", topic: "Health", difficulty: 2)
        ],
        "book|verb": [
            Entry(sentence: "We should book train tickets early before the holiday weekend sells out.", translation: "Chúng ta nên đặt vé tàu sớm trước khi kỳ nghỉ cuối tuần hết chỗ.", topic: "Travel", difficulty: 1),
            Entry(sentence: "He called the clinic to book a dental checkup for Monday morning.", translation: "Anh ấy gọi tới phòng khám để đặt lịch khám răng sáng thứ Hai.", topic: "Health", difficulty: 2),
            Entry(sentence: "You can book a quiet study room online with your student card.", translation: "Bạn có thể đặt phòng tự học yên tĩnh trực tuyến bằng thẻ sinh viên.", topic: "Education", difficulty: 2)
        ],
        "bank|river": [
            Entry(sentence: "Tall willow trees grow along the muddy bank of the river.", translation: "Những hàng liễu cao mọc dọc theo bờ sông đầy phù sa.", topic: "Environment", difficulty: 2),
            Entry(sentence: "Picnic families gathered on the grassy bank to watch the sunset.", translation: "Các gia đình dã ngoại tụ họp trên bờ cỏ để ngắm hoàng hôn.", topic: "Daily Life", difficulty: 2)
        ],
        "computer": [
            Entry(sentence: "The school upgraded every computer in the science lab before the new term.", translation: "Nhà trường nâng cấp toàn bộ máy tính trong phòng thí nghiệm trước học kỳ mới.", topic: "Education", difficulty: 1),
            Entry(sentence: "Restarting your computer often clears temporary memory glitches.", translation: "Khởi động lại máy tính thường xử lý được các trục trặc bộ nhớ tạm.", topic: "Technology", difficulty: 2),
            Entry(sentence: "Cloud backups protect work files even if a computer suddenly breaks down.", translation: "Sao lưu đám mây bảo vệ tài liệu ngay cả khi máy tính bỗng dưng hỏng.", topic: "Work", difficulty: 2)
        ],
        "teacher": [
            Entry(sentence: "Our physics teacher uses everyday objects to demonstrate complex forces.", translation: "Giáo viên vật lý của chúng tôi dùng đồ vật quen thuộc để minh họa các lực phức tạp.", topic: "Education", difficulty: 1),
            Entry(sentence: "An encouraging teacher gives constructive feedback rather than harsh criticism.", translation: "Một giáo viên truyền cảm hứng luôn góp ý mang tính xây dựng thay vì chê trách nặng nề.", topic: "Education", difficulty: 2),
            Entry(sentence: "After class, the teacher stayed behind to help exchange students.", translation: "Sau giờ học, giáo viên ở lại để hướng dẫn thêm cho sinh viên trao đổi.", topic: "Communication", difficulty: 2)
        ],
        "student": [
            Entry(sentence: "Every first-year student receives a campus map during orientation week.", translation: "Mỗi sinh viên năm nhất đều nhận được bản đồ trường trong tuần định hướng.", topic: "Education", difficulty: 1),
            Entry(sentence: "The exchange student quickly adapted to cooking local dishes at home.", translation: "Bạn sinh viên trao đổi nhanh chóng thích nghi với việc tự nấu món địa phương ở nhà.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "Taking short notes helps a student recall key arguments in lectures.", translation: "Ghi chú ngắn gọn giúp học sinh nhớ lại các luận điểm chính trong bài giảng.", topic: "Education", difficulty: 2)
        ],
        "hospital": [
            Entry(sentence: "The regional hospital opened a dedicated clinic for preventive health screenings.", translation: "Bệnh viện khu vực đã mở phòng khám chuyên tầm soát sức khỏe dự phòng.", topic: "Health", difficulty: 1),
            Entry(sentence: "Ambulances follow a priority lane to reach the emergency hospital faster.", translation: "Xe cứu thương đi theo làn ưu tiên để tới bệnh viện cấp cứu nhanh hơn.", topic: "Transport", difficulty: 2),
            Entry(sentence: "Volunteers delivered fresh flowers to patients staying at the children's hospital.", translation: "Tình nguyện viên mang hoa tươi tặng các bệnh nhi đang điều trị tại bệnh viện.", topic: "Daily Life", difficulty: 2)
        ],
        "medicine": [
            Entry(sentence: "Keep all prescription medicine in a cool cupboard away from young children.", translation: "Hãy cất mọi loại thuốc kê đơn trong tủ mát tránh xa tầm tay trẻ nhỏ.", topic: "Health", difficulty: 1),
            Entry(sentence: "Advances in modern medicine have dramatically raised average life expectancy.", translation: "Những tiến bộ trong y học hiện đại đã nâng cao đáng kể tuổi thọ trung bình.", topic: "Science", difficulty: 2),
            Entry(sentence: "The pharmacist reminded him to finish the full course of medicine.", translation: "Dược sĩ nhắc anh ấy uống hết cả liệu trình thuốc.", topic: "Health", difficulty: 2)
        ],
        "architect": [
            Entry(sentence: "The landscape architect turned an abandoned railway into a shaded public park.", translation: "Kiến trúc sư cảnh quan đã biến tuyến đường sắt bỏ hoang thành công viên rợp bóng cây.", topic: "Cities", difficulty: 2),
            Entry(sentence: "Clients meet with the architect early to discuss natural daylight and airflow.", translation: "Khách hàng họp sớm với kiến trúc sư để bàn về ánh sáng tự nhiên và thông gió.", topic: "Architecture", difficulty: 2),
            Entry(sentence: "A skilled architect balances structural safety with visual warmth.", translation: "Một kiến trúc sư giỏi cân bằng giữa an toàn kết cấu và vẻ ấm áp thẩm mỹ.", topic: "Architecture", difficulty: 2)
        ],
        "building": [
            Entry(sentence: "Solar glass covers the south facade of the new municipal office building.", translation: "Kính năng lượng mặt trời phủ kín mặt nam của tòa nhà văn phòng mới.", topic: "Energy", difficulty: 2),
            Entry(sentence: "Historic stone buildings give the old harbour district its distinctive character.", translation: "Những tòa nhà đá cổ tạo nên nét đặc trưng riêng cho khu bến cảng xưa.", topic: "Culture", difficulty: 2),
            Entry(sentence: "Fire exits inside every tall building must remain clear at all times.", translation: "Lối thoát hiểm bên trong mỗi tòa nhà cao tầng phải luôn thông thoáng.", topic: "Cities", difficulty: 2)
        ],
        "design": [
            Entry(sentence: "Product teams design onboarding screens so newcomers feel confident immediately.", translation: "Nhóm sản phẩm thiết kế màn hình hướng dẫn để người mới tự tin sử dụng ngay.", topic: "Technology", difficulty: 2),
            Entry(sentence: "Engineers design lightweight bridges that withstand strong coastal winds.", translation: "Các kỹ sư thiết kế những cây cầu nhẹ nhưng chịu được gió biển mạnh.", topic: "Architecture", difficulty: 2),
            Entry(sentence: "Urban planners design wider pavements to encourage walking to school.", translation: "Nhà quy hoạch đô thị thiết kế vỉa hè rộng hơn để khuyến khích đi bộ tới trường.", topic: "Transport", difficulty: 2)
        ],
        "efficient": [
            Entry(sentence: "Electric buses offer an efficient alternative to single-occupant commuter cars.", translation: "Xe buýt điện mang lại lựa chọn hiệu quả thay cho ô tô cá nhân đi làm hằng ngày.", topic: "Transport", difficulty: 2),
            Entry(sentence: "Batching similar errands into one trip is an efficient use of Saturday morning.", translation: "Gom các việc lặt vặt vào một chuyến đi là cách sử dụng sáng thứ Bảy rất hiệu quả.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "Modern heat pumps provide an efficient way to warm homes during winter.", translation: "Máy bơm nhiệt hiện đại là giải pháp hiệu quả để sưởi ấm nhà vào mùa đông.", topic: "Energy", difficulty: 2)
        ],
        "improve": [
            Entry(sentence: "Installing better street lighting helped improve pedestrian safety at night.", translation: "Lắp đặt đèn đường tốt hơn đã giúp cải thiện an toàn cho người đi bộ ban đêm.", topic: "Cities", difficulty: 2),
            Entry(sentence: "Twenty minutes of brisk walking daily can noticeably improve sleep quality.", translation: "Đi bộ nhanh hai mươi phút mỗi ngày có thể cải thiện rõ rệt chất lượng giấc ngủ.", topic: "Health", difficulty: 2),
            Entry(sentence: "Clear written feedback allows junior staff to improve their reports quickly.", translation: "Phản hồi bằng văn bản rõ ràng giúp nhân viên mới nhanh chóng cải thiện báo cáo.", topic: "Work", difficulty: 2)
        ],
        "achieve": [
            Entry(sentence: "Breaking large targets into weekly milestones helps learners achieve lasting progress.", translation: "Chia mục tiêu lớn thành từng mốc tuần giúp người học đạt được tiến bộ bền vững.", topic: "Education", difficulty: 2),
            Entry(sentence: "Cooperation between coastal towns is needed to achieve cleaner waters.", translation: "Cần sự hợp tác giữa các thị trấn ven biển để đạt được nguồn nước sạch hơn.", topic: "Environment", difficulty: 2),
            Entry(sentence: "Steady daily practice helped the orchestra achieve remarkable precision.", translation: "Sự luyện tập đều đặn hằng ngày giúp dàn nhạc đạt được độ chuẩn xác đáng nể.", topic: "Culture", difficulty: 2)
        ],
        "opportunity": [
            Entry(sentence: "The summer internship offered a rare opportunity to shadow senior researchers.", translation: "Kỳ thực tập mùa hè mang đến cơ hội hiếm có để theo học các nhà nghiên cứu kỳ cựu.", topic: "Work", difficulty: 2),
            Entry(sentence: "Evening community classes create an opportunity for neighbours to learn together.", translation: "Các lớp học cộng đồng buổi tối tạo cơ hội để hàng xóm cùng học hỏi.", topic: "Communication", difficulty: 2),
            Entry(sentence: "A delayed flight gave us an unexpected opportunity to explore the city.", translation: "Chuyến bay bị trễ vô tình cho chúng tôi cơ hội khám phá thêm thành phố.", topic: "Travel", difficulty: 2)
        ],
        "travel": [
            Entry(sentence: "Many researchers travel by rail between European capitals to reduce emissions.", translation: "Nhiều nhà nghiên cứu di chuyển bằng tàu hỏa giữa các thủ đô châu Âu để giảm phát thải.", topic: "Environment", difficulty: 2),
            Entry(sentence: "Offline translation packs are essential when you travel across rural regions.", translation: "Gói dịch ngoại tuyến rất cần thiết khi bạn đi du lịch qua các vùng nông thôn.", topic: "Travel", difficulty: 2),
            Entry(sentence: "Light luggage lets solo hikers travel comfortably between mountain villages.", translation: "Hành lý gọn nhẹ giúp người đi bộ đường dài di chuyển thoải mái giữa các bản làng.", topic: "Travel", difficulty: 2)
        ],
        "journey": [
            Entry(sentence: "We packed sandwiches and thermoses before starting the six-hour coastal journey.", translation: "Chúng tôi chuẩn bị bánh mì kẹp và bình giữ nhiệt trước khi bắt đầu hành trình ven biển sáu tiếng.", topic: "Travel", difficulty: 2),
            Entry(sentence: "Express rail lines cut the daily commute journey in half for suburban workers.", translation: "Tuyến tàu tốc hành rút ngắn một nửa hành trình đi làm hằng ngày cho lao động ngoại ô.", topic: "Transport", difficulty: 2),
            Entry(sentence: "Every small review session moves you forward along your fluency journey.", translation: "Mỗi buổi ôn tập ngắn đều đưa bạn tiến thêm một bước trên hành trình thông thạo ngôn ngữ.", topic: "Education", difficulty: 2)
        ],
        "hairdryer": [
            Entry(sentence: "Every hotel room provides a compact hairdryer inside the bathroom drawer.", translation: "Mỗi phòng khách sạn đều trang bị sẵn máy sấy tóc gọn nhẹ trong ngăn kéo phòng tắm.", topic: "Travel", difficulty: 1),
            Entry(sentence: "Remember to unplug the hairdryer immediately after drying your hair.", translation: "Hãy nhớ rút phích cắm máy sấy tóc ngay sau khi sấy xong.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "She packed a foldable dual-voltage hairdryer for her overseas conference.", translation: "Cô ấy mang theo máy sấy tóc gấp gọn hai mức điện áp cho chuyến công tác nước ngoài.", topic: "Travel", difficulty: 2)
        ],
        "conversation": [
            Entry(sentence: "A brief hallway conversation sparked the solution to our scheduling problem.", translation: "Một cuộc trò chuyện ngắn ở hành lang đã gợi mở lời giải cho bài toán xếp lịch.", topic: "Work", difficulty: 2),
            Entry(sentence: "Listening closely is just as important as speaking in any meaningful conversation.", translation: "Lắng nghe chăm chú cũng quan trọng ngang với nói trong bất kỳ cuộc trò chuyện ý nghĩa nào.", topic: "Communication", difficulty: 2),
            Entry(sentence: "Natural idioms make a casual conversation sound much more relaxed.", translation: "Các thành ngữ tự nhiên khiến cuộc trò chuyện thân mật trở nên thoải mái hơn nhiều.", topic: "Communication", difficulty: 2)
        ],
        "express": [
            Entry(sentence: "Young artists express complex feelings about city life through street murals.", translation: "Các nghệ sĩ trẻ bày tỏ cảm xúc phức tạp về đời sống đô thị qua tranh tường.", topic: "Culture", difficulty: 2),
            Entry(sentence: "Learning precise verbs helps speakers express opinions clearly in meetings.", translation: "Học động từ chuẩn xác giúp người nói diễn đạt quan điểm rõ ràng trong cuộc họp.", topic: "Work", difficulty: 2),
            Entry(sentence: "Voters gathered to express support for safer neighbourhood bike lanes.", translation: "Cử tri tập trung bày tỏ sự ủng hộ đối với các làn xe đạp an toàn hơn trong khu phố.", topic: "Cities", difficulty: 2)
        ],
        "clarify": [
            Entry(sentence: "Please clarify the return deadline before signing the rental agreement.", translation: "Vui lòng làm rõ hạn trả nhà trước khi ký hợp đồng thuê.", topic: "Housing", difficulty: 2),
            Entry(sentence: "Visual diagrams help clarify how the spacing algorithm schedules reviews.", translation: "Biểu đồ trực quan giúp làm rõ cách thuật toán lặp lại sắp xếp lịch ôn tập.", topic: "Technology", difficulty: 2),
            Entry(sentence: "The spokesperson held a short briefing to clarify the new transit rules.", translation: "Người phát ngôn tổ chức họp ngắn để giải thích rõ quy định giao thông mới.", topic: "Government", difficulty: 2)
        ],
        "negotiate": [
            Entry(sentence: "Union representatives met with management to negotiate safer night-shift schedules.", translation: "Đại diện công đoàn họp với ban quản lý để đàm phán lịch làm ca đêm an toàn hơn.", topic: "Work", difficulty: 2),
            Entry(sentence: "Small shops often negotiate lower shipping rates by sharing delivery trucks.", translation: "Các cửa hàng nhỏ thường thương lượng phí vận chuyển thấp hơn bằng cách ghép chuyến giao hàng.", topic: "Economy", difficulty: 2),
            Entry(sentence: "Diplomats worked all weekend to negotiate a clean-water treaty.", translation: "Các nhà ngoại giao làm việc suốt cuối tuần để đàm phán hiệp ước nguồn nước sạch.", topic: "Government", difficulty: 3)
        ],
        "revenue": [
            Entry(sentence: "Ticket sales from summer festivals generate vital revenue for town museums.", translation: "Tiền bán vé từ các lễ hội mùa hè tạo nguồn doanh thu quan trọng cho bảo tàng thị trấn.", topic: "Culture", difficulty: 2),
            Entry(sentence: "Subscription renewals stabilized monthly revenue during the quiet season.", translation: "Gia hạn gói đăng ký giúp ổn định doanh thu hằng tháng trong mùa thấp điểm.", topic: "Economy", difficulty: 2),
            Entry(sentence: "A sharp drop in tourism revenue forced hotels to rethink off-peak pricing.", translation: "Sự sụt giảm mạnh doanh thu du lịch buộc các khách sạn xem xét lại giá mùa thấp điểm.", topic: "Tourism", difficulty: 3)
        ],
        "strategy": [
            Entry(sentence: "Reviewing mistakes right before sleep became her favourite memory strategy.", translation: "Ôn lại lỗi sai ngay trước khi ngủ trở thành chiến lược ghi nhớ yêu thích của cô ấy.", topic: "Education", difficulty: 2),
            Entry(sentence: "Coastal cities adopted a long-term strategy to plant protective mangrove belts.", translation: "Các thành phố ven biển áp dụng chiến lược dài hạn trồng dải rừng ngập mặn phòng hộ.", topic: "Environment", difficulty: 2),
            Entry(sentence: "Diversifying suppliers proved a smart strategy when shipping ports congested.", translation: "Đa dạng hóa nhà cung cấp tỏ ra là chiến lược khôn ngoan khi cảng biển ùn ứ.", topic: "Globalisation", difficulty: 3)
        ],
        "sustainable": [
            Entry(sentence: "Refilling glass bottles is a simple step toward more sustainable shopping habits.", translation: "Tái nạp chai thủy tinh là bước đơn giản hướng tới thói quen mua sắm bền vững hơn.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "Forestry teams practice sustainable logging so new saplings replace felled trees.", translation: "Đội lâm nghiệp khai thác bền vững để cây non kịp thay thế những cây đã đốn.", topic: "Environment", difficulty: 2),
            Entry(sentence: "Clean rail links are vital for sustainable tourism in fragile alpine valleys.", translation: "Tuyến đường sắt sạch rất quan trọng cho du lịch bền vững ở các thung lũng núi cao nhạy cảm.", topic: "Tourism", difficulty: 3)
        ],
        "significant": [
            Entry(sentence: "Cutting screen notifications produced a significant jump in evening reading focus.", translation: "Tắt bớt thông báo điện thoại tạo ra bước nhảy đáng kể về độ tập trung đọc sách buổi tối.", topic: "Technology", difficulty: 2),
            Entry(sentence: "Archaeologists uncovered a significant collection of bronze tools near the harbour.", translation: "Các nhà khảo cổ phát hiện một bộ sưu tập công cụ đồng có giá trị gần bến cảng.", topic: "Culture", difficulty: 3),
            Entry(sentence: "Lower ferry fares led to a significant rise in island commuters.", translation: "Giá phà giảm dẫn đến mức tăng đáng kể số người đi làm qua đảo.", topic: "Transport", difficulty: 2)
        ],
        "perspective": [
            Entry(sentence: "Living in a small village gave him a calmer perspective on daily stress.", translation: "Sống ở một ngôi làng nhỏ mang lại cho anh góc nhìn điềm tĩnh hơn về áp lực hằng ngày.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "Teachers encourage debates so teenagers consider an issue from another perspective.", translation: "Giáo viên khuyến khích tranh luận để thanh thiếu niên nhìn nhận vấn đề từ góc nhìn khác.", topic: "Education", difficulty: 2),
            Entry(sentence: "From a financial perspective, repairing appliances beats replacing them yearly.", translation: "Từ góc độ tài chính, sửa chữa thiết bị vẫn lợi hơn thay mới hằng năm.", topic: "Economy", difficulty: 3)
        ],
        "furniture": [
            Entry(sentence: "Second-hand furniture markets help young renters furnish flats affordably.", translation: "Chợ đồ nội thất cũ giúp người thuê trẻ bài trí căn hộ với chi phí hợp lý.", topic: "Housing", difficulty: 2),
            Entry(sentence: "Heavy oak furniture lasted three generations without losing its polish.", translation: "Đồ nội thất gỗ sồi bền chắc suốt ba thế hệ mà không mất độ bóng.", topic: "Daily Life", difficulty: 2),
            Entry(sentence: "Minimalist apartment designs use folding furniture to save floor space.", translation: "Thiết kế căn hộ tối giản dùng nội thất gấp gọn để tiết kiệm diện tích sàn.", topic: "Architecture", difficulty: 2)
        ],
        "algorithm": [
            Entry(sentence: "A smart recommendation algorithm avoids repeating identical practice sentences.", translation: "Thuật toán gợi ý thông minh tránh lặp lại những câu luyện tập y hệt nhau.", topic: "Technology", difficulty: 2),
            Entry(sentence: "Navigation apps update their routing algorithm whenever a bridge closes.", translation: "Ứng dụng dẫn đường cập nhật thuật toán chọn lộ trình mỗi khi có cầu đóng sửa.", topic: "Transport", difficulty: 2),
            Entry(sentence: "Researchers audited the sorting algorithm to remove hidden bias.", translation: "Các nhà nghiên cứu kiểm tra lại thuật toán sắp xếp để loại bỏ thiên lệch ẩn.", topic: "Science", difficulty: 3)
        ],
        "database": [
            Entry(sentence: "Librarians searched the digital database to locate the out-of-print journal.", translation: "Thủ thư tra cứu cơ sở dữ liệu số để tìm tạp chí đã ngừng xuất bản.", topic: "Education", difficulty: 2),
            Entry(sentence: "Strict encryption keeps every patient record inside the hospital database private.", translation: "Mã hóa chặt chẽ giữ bí mật mọi hồ sơ bệnh nhân trong cơ sở dữ liệu bệnh viện.", topic: "Health", difficulty: 2),
            Entry(sentence: "Analysts queried the customer database to spot seasonal travel trends.", translation: "Chuyên viên phân tích truy vấn cơ sở dữ liệu khách hàng để nhận diện xu hướng du lịch theo mùa.", topic: "Work", difficulty: 2)
        ],
        "symptom": [
            Entry(sentence: "Persistent daytime fatigue can be an early symptom of poor sleep.", translation: "Mệt mỏi kéo dài ban ngày có thể là triệu chứng sớm của giấc ngủ kém.", topic: "Health", difficulty: 2),
            Entry(sentence: "Patients log each daily symptom in a pocket notebook before clinic visits.", translation: "Bệnh nhân ghi chép từng triệu chứng hằng ngày vào sổ tay trước khi tái khám.", topic: "Health", difficulty: 2),
            Entry(sentence: "Treat the root cause rather than hiding a temporary symptom.", translation: "Hãy điều trị nguyên nhân gốc rễ thay vì chỉ che giấu một triệu chứng tạm thời.", topic: "Health", difficulty: 2)
        ],
        "nutrition": [
            Entry(sentence: "School canteens improved child nutrition by adding steamed vegetables and fruit.", translation: "Căn tin trường học cải thiện dinh dưỡng trẻ em bằng cách bổ sung rau hấp và trái cây.", topic: "Education", difficulty: 2),
            Entry(sentence: "Clear nutrition labels make comparing sugar levels across drinks effortless.", translation: "Nhãn dinh dưỡng rõ ràng giúp so sánh lượng đường giữa các loại đồ uống thật dễ dàng.", topic: "Food", difficulty: 2),
            Entry(sentence: "Good nutrition and steady hydration support concentration during long exams.", translation: "Dinh dưỡng tốt và uống đủ nước hỗ trợ sự tập trung trong các kỳ thi dài.", topic: "Health", difficulty: 2)
        ],
        "analyze": [
            Entry(sentence: "Coastal scientists analyze satellite images to track shoreline erosion.", translation: "Các nhà khoa học ven biển phân tích ảnh vệ tinh để theo dõi xói mòn bờ biển.", topic: "Science", difficulty: 2),
            Entry(sentence: "Coaches analyze match footage every Monday to spot defensive gaps.", translation: "Huấn luyện viên phân tích băng ghi hình trận đấu mỗi thứ Hai để tìm kẽ hở phòng ngự.", topic: "Sport", difficulty: 2),
            Entry(sentence: "Reviewing wrong answers helps learners analyze which prepositions confuse them.", translation: "Xem lại lỗi sai giúp người học phân tích xem giới từ nào hay làm mình nhầm.", topic: "Education", difficulty: 2)
        ],
        "hypothesis": [
            Entry(sentence: "Soil samples from twenty farms supported the biologist's original hypothesis.", translation: "Mẫu đất từ hai mươi nông trại đã củng cố giả thuyết ban đầu của nhà sinh học.", topic: "Science", difficulty: 3),
            Entry(sentence: "When field observations disagreed, the team calmly revised their hypothesis.", translation: "Khi quan sát thực địa không trùng khớp, cả nhóm bình tĩnh điều chỉnh giả thuyết.", topic: "Science", difficulty: 3),
            Entry(sentence: "Every scientific hypothesis must remain open to careful testing.", translation: "Mọi giả thuyết khoa học đều phải sẵn sàng trước sự kiểm chứng cẩn trọng.", topic: "Education", difficulty: 3)
        ],
        "criterion": [
            Entry(sentence: "Durability is an essential criterion when choosing hiking boots for wet trails.", translation: "Độ bền là một tiêu chí thiết yếu khi chọn giày leo núi cho đường mòn ẩm ướt.", topic: "Travel", difficulty: 2),
            Entry(sentence: "Scholarship committees apply each published criterion consistently to every applicant.", translation: "Hội đồng học bổng áp dụng nhất quán từng tiêu chí đã công bố cho mọi ứng viên.", topic: "Education", difficulty: 3),
            Entry(sentence: "Fuel efficiency became the decisive criterion for the city's bus tender.", translation: "Mức tiết kiệm nhiên liệu trở thành tiêu chí quyết định trong gói thầu xe buýt thành phố.", topic: "Transport", difficulty: 3)
        ],
        "deadline": [
            Entry(sentence: "Setting a personal deadline two days early prevents last-minute panic.", translation: "Tự đặt hạn chót sớm hơn hai ngày giúp tránh hoảng loạn phút chót.", topic: "Work", difficulty: 2),
            Entry(sentence: "Grant applications submitted after the midnight deadline cannot be reviewed.", translation: "Hồ sơ xin tài trợ nộp sau hạn chót nửa đêm sẽ không thể được xét duyệt.", topic: "Education", difficulty: 2),
            Entry(sentence: "Designers met the print deadline despite a power cut on Tuesday.", translation: "Nhóm thiết kế vẫn kịp hạn chót in ấn dù thứ Ba bị mất điện.", topic: "Work", difficulty: 2)
        ],
        "invoice": [
            Entry(sentence: "Contractors email an itemized invoice once the roof repairs pass inspection.", translation: "Nhà thầu gửi hóa đơn kê chi tiết qua email ngay khi sửa mái đạt nghiệm thu.", topic: "Work", difficulty: 2),
            Entry(sentence: "Accounting keeps a digital copy of every paid supplier invoice for audits.", translation: "Phòng kế toán lưu bản sao số của mọi hóa đơn nhà cung cấp đã thanh toán để kiểm toán.", topic: "Economy", difficulty: 2),
            Entry(sentence: "The client settled the repair invoice within three working days.", translation: "Khách hàng đã thanh toán hóa đơn sửa chữa trong vòng ba ngày làm việc.", topic: "Work", difficulty: 2)
        ],
        "agenda": [
            Entry(sentence: "Community transit improvements topped the council's agenda on Wednesday evening.", translation: "Cải thiện giao thông công cộng đứng đầu chương trình nghị sự của hội đồng tối thứ Tư.", topic: "Government", difficulty: 2),
            Entry(sentence: "Circulating the meeting agenda early lets colleagues prepare concise updates.", translation: "Gửi trước lịch họp giúp đồng nghiệp chuẩn bị phần cập nhật súc tích.", topic: "Work", difficulty: 2),
            Entry(sentence: "Climate resilience now sits high on the global trade agenda.", translation: "Khả năng chống chịu khí hậu hiện nằm ở vị trí cao trong chương trình nghị sự thương mại toàn cầu.", topic: "Environment", difficulty: 3)
        ],
        "bill": [
            Entry(sentence: "Lawmakers debated the clean-air bill until late Thursday evening.", translation: "Các nhà lập pháp đã tranh luận về dự luật không khí sạch tới tối muộn thứ Năm.", topic: "Government", difficulty: 2),
            Entry(sentence: "Public hearings allowed local mayors to critique the housing bill.", translation: "Các phiên điều trần công khai giúp thị trưởng địa phương góp ý cho dự luật nhà ở.", topic: "Housing", difficulty: 3)
        ],
        "share": [
            Entry(sentence: "Commuters share electric scooters across the river bridge every weekday.", translation: "Người đi làm dùng chung xe trượt điện qua cầu bắc ngang sông mỗi ngày trong tuần.", topic: "Transport", difficulty: 2),
            Entry(sentence: "Scientists share open weather datasets to improve flood forecasts.", translation: "Các nhà khoa học chia sẻ bộ dữ liệu thời tiết mở để cải thiện dự báo lũ lụt.", topic: "Science", difficulty: 2)
        ]
    ]
}
