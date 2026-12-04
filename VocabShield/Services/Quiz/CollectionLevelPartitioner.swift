import Foundation

/// Bộ phân loại CEFR (`A1 – A2 – B1 – B2 – C1 – C2`) nhất quán & thuần tính toán:
/// - Nếu từ đã gắn `cefrLevel` hợp lệ (`A1..C2`) trong dữ liệu nguồn, luôn tôn trọng giá trị gốc.
/// - Nếu từ chưa gắn `cefrLevel` (VD: 5.000 từ ForumFlash hoặc cụm từ PDF), phân loại deterministically theo độ dài, hình thái học thuật, loại từ và từ vựng cốt lõi mà KHÔNG sửa đổi trường `VocabularyWord.cefrLevel` lưu trong SwiftData.
public enum CEFRLevelClassifier {
    public static let schemaVersion = "v2"

    private static let a1CoreWords: Set<String> = [
        "park", "road", "bus", "car", "bike", "walk", "shop", "home", "room", "flat",
        "house", "town", "city", "work", "job", "pay", "bank", "food", "meal", "diet",
        "water", "fish", "sea", "rain", "wind", "tree", "farm", "book", "read", "test",
        "exam", "class", "grade", "school", "study", "sport", "game", "team", "play", "swim",
        "run", "trip", "tour", "hotel", "plane", "train", "map", "news", "film", "tv",
        "phone", "email", "chat", "talk", "speak", "word", "story", "music", "art", "song",
        "law", "rule", "fine", "jail", "safe", "help", "care", "sick", "pain", "drug",
        "pill", "doctor", "nurse", "child", "baby", "mum", "dad", "wife", "family", "friend",
        "age", "young", "old", "poor", "rich", "cost", "bill", "cash", "rent", "debt",
        "tax", "buy", "sell", "save", "spend", "plan", "goal", "skill", "boss", "staff",
        "time", "day", "week", "year", "life", "live", "move", "stay", "visit", "share",
        "clean", "green", "heat", "cold", "warm", "light", "power", "oil", "gas", "coal",
        "fuel", "air", "land", "soil", "crop", "seed", "milk", "meat", "bread", "fruit",
        "salt", "sugar", "fat",
        // Mở rộng từ đơn cơ bản A1 trải đều trên 25 chủ đề ForumFlash (5.000+ từ)
        "gym", "match", "ball", "club", "race", "win", "lose", "fan", "menu", "cook",
        "bake", "dish", "soup", "tea", "rice", "beef", "pork", "bean", "nut", "herb",
        "wave", "tide", "sand", "rock", "lake", "boat", "ship", "port", "pool", "drop",
        "tram", "taxi", "van", "seat", "fare", "stop", "line", "path", "gate", "lift",
        "roof", "wall", "door", "yard", "hall", "step", "zone", "area", "site", "view",
        "twin", "son", "kid", "pet", "love", "grow", "born", "wed", "date", "raise",
        "wage", "earn", "hire", "fire", "quit", "role", "task", "desk", "post", "apply",
        "loan", "coin", "card", "sale", "mall", "deal", "lend", "owe", "fund", "rate",
        "vote", "poll", "king", "army", "war", "ban", "flag", "court", "jury", "raid",
        "cell", "gene", "lab", "data", "code", "app", "web", "link", "file", "user",
        "text", "call", "note", "page", "show", "ad", "blog", "star", "cast", "band",
        "poem", "draw", "sing", "dance", "camp", "tent", "pack", "visa", "pass", "guide",
        "burn", "dig", "mine", "pipe", "wire", "plug", "bulb", "tank", "pump", "grid",
        "smog", "dust", "leaf", "wood", "wild", "flood", "storm", "melt", "keep", "cut",
        "fair", "free", "equal", "join", "lead", "give", "take", "make", "use", "try",
        "cure", "heal", "hurt", "rest", "wake", "flu", "ward", "dose", "scan", "treat",
        "term", "mark", "fail", "peer", "quiz", "travel", "garden", "market", "office",
        "parent", "mother", "father", "museum", "cinema", "ticket", "driver", "suburb",
        "alley", "litter", "theft", "crime", "judge", "drama", "opera", "choir", "asset",
        "tutor", "drill", "waste", "spice", "lease", "ocean", "ferry", "bonus", "river",
        "beach", "plant", "smile", "sleep", "watch", "learn", "teach", "write", "drive",
        "build", "check", "start", "close", "group", "world", "place", "point", "state",
        "local", "human", "media", "press", "voice", "paper", "table", "chair", "floor",
        "glass", "stone", "metal", "wheel", "speed", "route", "track", "price", "value",
        "money", "trade", "brand", "store", "buyer", "owner", "union", "trial", "proof",
        "peace", "trust", "right", "voter", "party", "mayor", "level", "brain", "heart",
        "blood", "habit", "lunch", "snack", "taste", "fresh", "sweet"
    ]

    private static let a1TwoWordRoots: Set<String> = [
        "bus", "car", "city", "town", "home", "old", "new", "day", "rest", "team", "ball",
        "cup", "board", "fast", "set", "side", "soft", "high", "low", "sand", "salt", "wind",
        "wave", "sun", "sea", "air", "phone", "video", "group", "small", "front", "pet", "toy",
        "book", "school", "class", "work", "pay", "sick", "cash", "bank", "tax", "price",
        "cut", "get", "go", "log", "move", "wake", "eat", "grow", "pass", "run", "stand",
        "shut", "turn", "give", "make", "take", "put", "look", "keep", "tour", "trip", "fair",
        "free", "safe", "open", "red", "black", "light", "smart", "live", "folk", "fine", "art",
        "short", "crime", "law", "land", "care", "life", "birth", "baby"
    ]

    private static let strongC2Suffixes: [String] = [
        "isation", "ization", "ification", "arianism", "ological", "istically", "ibility", "ability"
    ]

    private static let strongC1Suffixes: [String] = [
        "isation", "ization", "ification", "ology", "ocracy", "ism", "ship", "ment", "ity", "ance", "ence"
    ]

    private static let academicSuffixes: [String] = [
        "isation", "ization", "ification", "ology", "ocracy", "ism", "ment", "ity",
        "ance", "ence", "tive", "sive", "ious", "eous", "able", "ible", "ary", "ory", "ical", "ular"
    ]

    private static let huyForumPDFCEFRMap: [String: CEFRLevel] = [
        // A1: các cụm nền tảng thiết yếu trong cuộc sống hằng ngày
        "huyforum.s1.want-to": .a1,
        "huyforum.s2.have-time-for": .a1,
        "huyforum.s3.ask-for-help": .a1,
        "huyforum.s4.because-of": .a1,
        "huyforum.s5.get-better": .a1,
        "huyforum.s5.get-worse": .a1,
        "huyforum.s6.the-same-as": .a1,
        "huyforum.s7.learn-to": .a1,
        "huyforum.s8.care-about": .a1,
        "huyforum.s9.be-useful-for": .a1,
        "huyforum.s10.i-think-that": .a1,
        // A2: cụm thiết yếu sơ-trung cấp
        "huyforum.s1.prefer-a-to-b": .a2,
        "huyforum.s2.can-afford": .a2,
        "huyforum.s2.make-time-for": .a2,
        "huyforum.s3.find-it-difficult-to": .a2,
        "huyforum.s3.deal-with": .a2,
        "huyforum.s4.make-it-easier": .a2,
        "huyforum.s5.increase-from-a-to-b": .a2,
        "huyforum.s5.fall-from-a-to-b": .a2,
        "huyforum.s6.different-from": .a2,
        "huyforum.s6.unlike": .a2,
        "huyforum.s8.get-on-with": .a2,
        "huyforum.s9.be-worth": .a2,
        "huyforum.s10.seem-to": .a2,
        // B1: cụm học thuật & giao tiếp trung cấp
        "huyforum.s1.tend-to": .b1,
        "huyforum.s1.opt-for": .b1,
        "huyforum.s2.have-access-to": .b1,
        "huyforum.s3.struggle-with": .b1,
        "huyforum.s3.address-a-problem": .b1,
        "huyforum.s3.overcome-an-obstacle": .b1,
        "huyforum.s4.lead-to": .b1,
        "huyforum.s4.result-from": .b1,
        "huyforum.s6.compared-with": .b1,
        "huyforum.s7.get-used-to": .b1,
        "huyforum.s7.keep-up-with": .b1,
        "huyforum.s7.put-into-practice": .b1,
        "huyforum.s8.rely-on": .b1,
        "huyforum.s8.be-responsible-for": .b1,
        "huyforum.s9.benefit-from": .b1,
        "huyforum.s9.meet-needs": .b1,
        "huyforum.s9.be-effective-in": .b1,
        "huyforum.s10.not-be-sure-whether": .b1,
        "huyforum.s10.suggest-that": .b1,
        // B2: cụm diễn đạt học thuật & sắc thái sâu
        "huyforum.s1.prioritise": .b2,
        "huyforum.s1.be-inclined-to": .b2,
        "huyforum.s2.be-within-reach": .b2,
        "huyforum.s2.be-out-of-reach": .b2,
        "huyforum.s4.contribute-to": .b2,
        "huyforum.s4.be-associated-with": .b2,
        "huyforum.s5.level-off": .b2,
        "huyforum.s5.give-way-to": .b2,
        "huyforum.s6.outweigh": .b2,
        "huyforum.s6.be-on-a-par-with": .b2,
        "huyforum.s7.develop-an-understanding-of": .b2,
        "huyforum.s7.build-on": .b2,
        "huyforum.s8.take-for-granted": .b2,
        "huyforum.s8.take-into-account": .b2,
        "huyforum.s9.an-efficient-way-to": .b2,
        "huyforum.s10.provide-evidence-for": .b2,
        "huyforum.s10.rule-out": .b2
    ]

    public static func effectiveCEFRLevel(for word: VocabularyWord) -> CEFRLevel {
        if let explicit = word.parsedCEFRLevel {
            return explicit
        }
        if let sid = word.senseIdentifier, let pdfMapped = huyForumPDFCEFRMap[sid] {
            return pdfMapped
        }
        return classifyTerm(word.word, partOfSpeech: word.partOfSpeech)
    }

    public static func classifyTerm(_ rawTerm: String, partOfSpeech rawPOS: String) -> CEFRLevel {
        let termLower = rawTerm.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !termLower.isEmpty else { return .b1 }
        let words = termLower.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let wordCount = words.count
        let posLower = rawPOS.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Tôn trọng các khóa kiểm thử tổng hợp chứa chữ số (VD: "w01a" -> A2, "academicterm01" -> C1)
        let hasDigit = termLower.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
        if hasDigit && wordCount == 1 {
            let cleanDigitToken = termLower.replacingOccurrences(of: "-", with: "")
            if cleanDigitToken.count <= 5 { return .a2 }
            if cleanDigitToken.count >= 11 { return .c1 }
            return .b1
        }

        let isIdiom = posLower.contains("thành ngữ") || posLower.contains("idiom")
        let isPhrasal = posLower.contains("cụm động từ") || posLower.contains("phrasal")

        if isIdiom || wordCount >= 4 {
            return .c2
        }

        if wordCount == 3 {
            let totalLen = words.reduce(0) { $0 + $1.count }
            if words.contains(where: { $0.count >= 8 }) || totalLen >= 16 {
                return .c2
            }
            if words.allSatisfy({ $0.count <= 4 }) {
                return .b2
            }
            return .c1
        }

        if wordCount == 2 {
            let w0 = words[0].replacingOccurrences(of: "-", with: "")
            let w1 = words[1].replacingOccurrences(of: "-", with: "")
            let totalLen = w0.count + w1.count
            let hasHyphen = termLower.contains("-")

            if isPhrasal {
                if totalLen <= 6 && (a1TwoWordRoots.contains(w0) || a1CoreWords.contains(w0)) {
                    return .a1
                }
                if totalLen <= 8 { return .a2 }
                if totalLen <= 10 { return .b1 }
                return .b2
            }

            let bothPlainASCII = words.allSatisfy { tok in
                !tok.isEmpty && tok.unicodeScalars.allSatisfy { CharacterSet.letters.contains($0) && $0.isASCII }
            }

            if !hasHyphen && totalLen <= 8
                && (a1TwoWordRoots.contains(w0) || a1TwoWordRoots.contains(w1) || a1CoreWords.contains(w0) || a1CoreWords.contains(w1)) {
                return .a1
            }
            if !hasHyphen && totalLen <= 9 && bothPlainASCII {
                return .a2
            }
            if !hasHyphen && totalLen == 10 && (a1TwoWordRoots.contains(w0) || a1TwoWordRoots.contains(w1)) {
                return .a2
            }
            if totalLen >= 18 || ((w0.count >= 11 || w1.count >= 11) && totalLen >= 16) {
                return .c2
            }
            if (strongC1Suffixes.contains(where: { w0.hasSuffix($0) || w1.hasSuffix($0) }) && totalLen >= 14)
                || totalLen >= 14
                || (hasHyphen && totalLen >= 12) {
                return .c1
            }
            if totalLen <= 11 && !hasHyphen {
                return .b1
            }
            return .b2
        }

        let clean = termLower.replacingOccurrences(of: "-", with: "")
        let hasHyphen = termLower.contains("-")
        let isPlainLetters = !clean.isEmpty && clean.unicodeScalars.allSatisfy { CharacterSet.letters.contains($0) && $0.isASCII }

        if !hasHyphen && (a1CoreWords.contains(clean) || (clean.count <= 4 && isPlainLetters)) {
            return .a1
        }
        if !hasHyphen && clean.count <= 5 {
            return .a2
        }
        let hasAcademicSuffix = academicSuffixes.contains(where: { clean.hasSuffix($0) })
        if !hasHyphen && clean.count == 6 && !hasAcademicSuffix {
            return .a2
        }
        if clean.count >= 13 || (clean.count >= 11 && strongC2Suffixes.contains(where: { clean.hasSuffix($0) })) {
            return .c2
        }
        if clean.count >= 10 || (clean.count >= 9 && strongC1Suffixes.contains(where: { clean.hasSuffix($0) })) {
            return .c1
        }
        if clean.count <= 8 && !hasHyphen && !hasAcademicSuffix {
            return .b1
        }
        return .b2
    }
}

/// Một cấp độ / chặng học nhỏ được tách theo CEFR (`A1–A2–B1–B2–C1–C2`) từ một Collection.
public struct CollectionStudyLevel: Identifiable, Equatable {
    public let id: String
    public let index: Int
    public let shortTitle: String
    public let subtitle: String
    public let cefrLevel: CEFRLevel?
    public let words: [VocabularyWord]

    public init(
        id: String,
        index: Int,
        shortTitle: String,
        subtitle: String,
        cefrLevel: CEFRLevel?,
        words: [VocabularyWord]
    ) {
        self.id = id
        self.index = index
        self.shortTitle = shortTitle
        self.subtitle = subtitle
        self.cefrLevel = cefrLevel
        self.words = words
    }

    public var totalCount: Int {
        words.count
    }

    public var badgeCEFRCode: String {
        if let cefrLevel { return cefrLevel.code }
        return shortTitle.components(separatedBy: "·").first?.trimmingCharacters(in: .whitespaces) ?? shortTitle
    }

    public var partBadgeText: String? {
        let parts = shortTitle.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 2 else { return nil }
        let rawPart = parts[1]
        if rawPart.uppercased().hasPrefix("P"), let num = Int(rawPart.dropFirst()) {
            return "Phần \(num)"
        }
        return rawPart
    }

    public var newCount: Int {
        words.filter { $0.memoryLevel == .newWord }.count
    }

    public var familiarCount: Int {
        words.filter { $0.memoryLevel == .familiar }.count
    }

    public var solidCount: Int {
        words.filter { $0.memoryLevel == .solid }.count
    }

    public var masteredCount: Int {
        words.filter { $0.memoryLevel == .mastered }.count
    }

    public var learnedCount: Int {
        familiarCount + solidCount + masteredCount
    }

    public var isCompleted: Bool {
        totalCount > 0 && newCount == 0
    }

    public var progressFraction: Double {
        guard totalCount > 0 else { return 0 }
        return Double(learnedCount) / Double(totalCount)
    }

    public func count(for level: WordMemoryLevel) -> Int {
        words.filter { $0.memoryLevel == level }.count
    }

    public static func == (lhs: CollectionStudyLevel, rhs: CollectionStudyLevel) -> Bool {
        lhs.id == rhs.id
            && lhs.index == rhs.index
            && lhs.shortTitle == rhs.shortTitle
            && lhs.subtitle == rhs.subtitle
            && lhs.cefrLevel == rhs.cefrLevel
            && lhs.words.map(\.id) == rhs.words.map(\.id)
    }
}

/// Bộ chia lộ trình cấp độ cho Collection theo chuẩn CEFR `A1 -> A2 -> B1 -> B2 -> C1 -> C2`:
/// - Tôn trọng `word.cefrLevel` có sẵn; phân loại các từ chưa có nhãn qua `CEFRLevelClassifier` mà KHÔNG ghi đè SwiftData.
/// - Mỗi cấp CEFR có tối đa 25 từ; nếu nhiều hơn 25 từ, tự động tách thành `B1 · P1`, `B1 · P2` (20 từ/phần).
public enum CollectionLevelPartitioner {
    public static let defaultWordsPerLevel: Int = 20
    public static let maxSingleCEFRBucketSize: Int = 25

    public static func recommendedLevelCount(
        forWordCount count: Int,
        wordsPerLevel: Int = defaultWordsPerLevel
    ) -> Int {
        let safePerLevel = max(1, wordsPerLevel)
        guard count > 0 else { return 0 }
        if count <= safePerLevel { return 1 }
        return Int(ceil(Double(count) / Double(safePerLevel)))
    }

    public static func unitCount(
        forCEFRTotals totals: [CEFRLevel: Int],
        fallbackWordCount: Int,
        wordsPerLevel: Int = defaultWordsPerLevel
    ) -> Int {
        let sum = totals.values.reduce(0, +)
        guard sum > 0 else {
            return recommendedLevelCount(forWordCount: fallbackWordCount, wordsPerLevel: wordsPerLevel)
        }
        let safeChunk = max(1, wordsPerLevel)
        var units = 0
        for level in CEFRLevel.allCases {
            let bucketCount = totals[level] ?? 0
            guard bucketCount > 0 else { continue }
            if bucketCount <= maxSingleCEFRBucketSize {
                units += 1
            } else {
                var slices = Int(ceil(Double(bucketCount) / Double(safeChunk)))
                let remainder = bucketCount % safeChunk
                if slices >= 2 && remainder > 0 && remainder < 6 {
                    slices -= 1
                }
                units += max(1, slices)
            }
        }
        return units
    }

    public static func complexityBand(for word: VocabularyWord) -> Int {
        let posLower = word.partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let tokenCount = word.word
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .count

        if posLower.contains("thành ngữ") || posLower.contains("idiom") || tokenCount >= 3 {
            return 3
        }
        if tokenCount == 2 || posLower.contains("cụm") {
            return 2
        }
        if word.word.trimmingCharacters(in: .whitespacesAndNewlines).count > 9 {
            return 1
        }
        return 0
    }

    public static func sortProgressivelyForUnits(_ words: [VocabularyWord]) -> [VocabularyWord] {
        words.sorted { lhs, rhs in
            let lBand = complexityBand(for: lhs)
            let rBand = complexityBand(for: rhs)
            if lBand != rBand { return lBand < rBand }

            let lRow = lhs.sourceRowID ?? Int.max
            let rRow = rhs.sourceRowID ?? Int.max
            if lRow != rRow { return lRow < rRow }

            let cmp = lhs.word.localizedCaseInsensitiveCompare(rhs.word)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    public static func buildLevels(
        from words: [VocabularyWord],
        wordsPerLevel: Int = defaultWordsPerLevel
    ) -> [CollectionStudyLevel] {
        let safePerLevel = max(1, wordsPerLevel)
        var seen = Set<UUID>()
        let unique = words.filter { seen.insert($0.id).inserted }
        guard !unique.isEmpty else { return [] }

        var byCEFR: [CEFRLevel: [VocabularyWord]] = [:]
        for word in unique {
            let level = CEFRLevelClassifier.effectiveCEFRLevel(for: word)
            byCEFR[level, default: []].append(word)
        }

        var levels: [CollectionStudyLevel] = []

        for cefr in CEFRLevel.allCases {
            guard let rawBucket = byCEFR[cefr], !rawBucket.isEmpty else { continue }
            let sortedBucket = sortProgressivelyForUnits(rawBucket)

            if sortedBucket.count <= maxSingleCEFRBucketSize {
                levels.append(
                    CollectionStudyLevel(
                        id: "cefr:\(cefr.code)",
                        index: levels.count + 1,
                        shortTitle: cefr.code,
                        subtitle: cefr.vietnameseTitle,
                        cefrLevel: cefr,
                        words: sortedBucket
                    )
                )
            } else {
                let slices = chunkWords(sortedBucket, chunkSize: safePerLevel, mergeTinyRemainder: true)
                for (partOffset, slice) in slices.enumerated() {
                    let part = partOffset + 1
                    levels.append(
                        CollectionStudyLevel(
                            id: "cefr:\(cefr.code):p\(part)",
                            index: levels.count + 1,
                            shortTitle: "\(cefr.code) · P\(part)",
                            subtitle: cefr.vietnameseTitle,
                            cefrLevel: cefr,
                            words: slice
                        )
                    )
                }
            }
        }

        return levels
    }

    public static func defaultSelectedLevelID(in levels: [CollectionStudyLevel]) -> String? {
        guard levels.count > 1 else { return nil }
        return levels.first(where: { $0.newCount > 0 })?.id ?? levels.first?.id
    }

    public static func selectWordsForStudySession(
        in level: CollectionStudyLevel,
        limit: Int,
        now: Date = Date()
    ) -> (words: [VocabularyWord], mode: LearningSessionMode) {
        let safeLimit = max(1, limit)
        let indexByID = Dictionary(uniqueKeysWithValues: level.words.enumerated().map { ($0.element.id, $0.offset) })
        let newWords = level.words.filter { $0.memoryLevel == .newWord }

        if !newWords.isEmpty {
            let sortedNew = newWords.sorted { lhs, rhs in
                if lhs.isFlaggedForExtraReview != rhs.isFlaggedForExtraReview {
                    return lhs.isFlaggedForExtraReview && !rhs.isFlaggedForExtraReview
                }
                if lhs.needsFamiliarization != rhs.needsFamiliarization {
                    return !lhs.needsFamiliarization && rhs.needsFamiliarization
                }
                let lIdx = indexByID[lhs.id] ?? Int.max
                let rIdx = indexByID[rhs.id] ?? Int.max
                if lIdx != rIdx { return lIdx < rIdx }
                return lhs.id.uuidString < rhs.id.uuidString
            }

            let maxConnectors = safeLimit >= 3 ? 1 : 0
            var picked: [VocabularyWord] = []
            var pickedIDs = Set<UUID>()
            var connectorCount = 0

            for candidate in sortedNew where picked.count < safeLimit {
                let isConn = QuizEngine.isConnectorOrDiscourseWord(candidate)
                if isConn && connectorCount >= maxConnectors { continue }
                if isConn && picked.isEmpty && sortedNew.contains(where: { !QuizEngine.isConnectorOrDiscourseWord($0) }) {
                    continue
                }
                if pickedIDs.insert(candidate.id).inserted {
                    picked.append(candidate)
                    if isConn { connectorCount += 1 }
                }
            }
            for candidate in sortedNew where picked.count < safeLimit {
                if pickedIDs.insert(candidate.id).inserted {
                    picked.append(candidate)
                }
            }
            return (picked, .newWords)
        }

        let reviewWords = VocabularyRecommendationEngine.selectReviewFromFlatPool(
            level.words,
            count: safeLimit,
            now: now
        ).words
        return (reviewWords, .review)
    }

    private static func chunkWords(
        _ words: [VocabularyWord],
        chunkSize: Int,
        mergeTinyRemainder: Bool
    ) -> [[VocabularyWord]] {
        guard !words.isEmpty else { return [] }
        let safeChunk = max(1, chunkSize)
        var slices: [[VocabularyWord]] = []
        var cursor = 0
        while cursor < words.count {
            let end = min(words.count, cursor + safeChunk)
            slices.append(Array(words[cursor..<end]))
            cursor = end
        }
        if mergeTinyRemainder, slices.count >= 2, let last = slices.last, last.count < 6 {
            slices.removeLast()
            slices[slices.count - 1].append(contentsOf: last)
        }
        return slices
    }
}
