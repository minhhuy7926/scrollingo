import Foundation

/// Phân loại nguyên nhân sai / trạng thái đánh giá thông minh (§14 Learning Engine V2).
public enum AnswerErrorType: String, Codable, CaseIterable, Sendable {
    case none = "none"
    case forgotten = "forgotten"
    case minorTypo = "minorTypo"
    case wrongWordForm = "wrongWordForm"
    case validAlternativeNotTarget = "validAlternativeNotTarget"
    case wrongMeaning = "wrongMeaning"
    case wrongContext = "wrongContext"
    case audioOrSpeechIssue = "audioOrSpeechIssue"
}

/// Kết quả chi tiết từ `AnswerEvaluator` tách bạch đáp án đúng, đồng nghĩa hợp lệ, sai dạng từ và lỗi gõ phím nhỏ.
public struct AnswerEvaluationOutcome: Sendable, Equatable {
    public let resultType: ReviewResultType
    public let errorType: AnswerErrorType
    public let normalizedUserAnswer: String
    public let matchedVariant: String?
    public let isMinorTypo: Bool
    public let isAcceptedAlternativeOnly: Bool
    public let feedbackNote: String?

    public init(
        resultType: ReviewResultType,
        errorType: AnswerErrorType,
        normalizedUserAnswer: String,
        matchedVariant: String? = nil,
        isMinorTypo: Bool = false,
        isAcceptedAlternativeOnly: Bool = false,
        feedbackNote: String? = nil
    ) {
        self.resultType = resultType
        self.errorType = errorType
        self.normalizedUserAnswer = normalizedUserAnswer
        self.matchedVariant = matchedVariant
        self.isMinorTypo = isMinorTypo
        self.isAcceptedAlternativeOnly = isAcceptedAlternativeOnly
        self.feedbackNote = feedbackNote
    }
}

/// Thành phần đánh giá câu trả lời thống nhất cho Học mới, Ôn tập và Quiz mở khóa Screen Time (§3 & §14).
public enum AnswerEvaluator {
    /// Chuẩn hóa chuỗi cho bài tự nhớ ngữ cảnh: giữ nguyên giới từ & trật tự từ, gộp khoảng trắng thừa.
    public static func normalizeContextualAnswer(_ text: String) -> String {
        let trimmed = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)
            .lowercased()
        return trimmed
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .joined(separator: " ")
    }

    /// Chuẩn hóa các cặp chính tả Anh - Anh / Anh - Mỹ phổ biến về dạng đối chiếu chuẩn.
    public static func normalizeUKUSSpelling(_ text: String) -> String {
        let base = normalizeContextualAnswer(text)
        guard !base.isEmpty else { return base }

        let exactUKToUS: [String: String] = [
            "colour": "color",
            "colours": "colors",
            "coloured": "colored",
            "colouring": "coloring",
            "favour": "favor",
            "favours": "favors",
            "favoured": "favored",
            "favourite": "favorite",
            "behaviour": "behavior",
            "behaviours": "behaviors",
            "behavioural": "behavioral",
            "labour": "labor",
            "labours": "labors",
            "neighbour": "neighbor",
            "neighbours": "neighbors",
            "neighbourhood": "neighborhood",
            "honour": "honor",
            "humour": "humor",
            "centre": "center",
            "centres": "centers",
            "theatre": "theater",
            "theatres": "theaters",
            "metre": "meter",
            "metres": "meters",
            "fibre": "fiber",
            "fibres": "fibers",
            "analyse": "analyze",
            "analysed": "analyzed",
            "analysing": "analyzing",
            "analyses": "analyzes",
            "organise": "organize",
            "organised": "organized",
            "organising": "organizing",
            "organisation": "organization",
            "prioritise": "prioritize",
            "prioritised": "prioritized",
            "prioritising": "prioritizing",
            "urbanisation": "urbanization",
            "urbanise": "urbanize",
            "globalisation": "globalization",
            "travelling": "traveling",
            "travelled": "traveled",
            "traveller": "traveler",
            "cancelling": "canceling",
            "cancelled": "canceled",
            "levelling": "leveling",
            "levelled": "leveled",
            "signalling": "signaling",
            "signalled": "signaled",
            "programme": "program",
            "programmes": "programs",
            "catalogue": "catalog",
            "catalogues": "catalogs",
            "dialogue": "dialog",
            "dialogues": "dialogs",
            "defence": "defense",
            "offence": "offense",
            "practise": "practice",
            "licence": "license"
        ]

        let tokens = base.split(separator: " ").map { rawToken -> String in
            let token = String(rawToken)
            if let mapped = exactUKToUS[token] {
                return mapped
            }
            if token.hasSuffix("isation"), token.count > 7 {
                return String(token.dropLast(7)) + "ization"
            }
            if token.hasSuffix("isations"), token.count > 8 {
                return String(token.dropLast(8)) + "izations"
            }
            if token.hasSuffix("ising"), token.count > 5 {
                return String(token.dropLast(5)) + "izing"
            }
            if token.hasSuffix("ised"), token.count > 4 {
                return String(token.dropLast(4)) + "ized"
            }
            if token.hasSuffix("ise"), token.count > 4 {
                return String(token.dropLast(3)) + "ize"
            }
            return token
        }
        return tokens.joined(separator: " ")
    }

    /// Đánh giá chi tiết câu trả lời tự nhớ / điền câu theo quy chuẩn §14.
    public static func evaluateContextualRecallDetailed(
        userAnswer: String,
        expectedAnswer: String,
        targetWord: String? = nil,
        acceptedAnswers: [String] = [],
        contextualAlternatives: [String] = [],
        knownInflections: [String] = [],
        commonDistractors: [String] = [],
        hintLevel: HintLevel = .none,
        isAfterReveal: Bool = false
    ) -> AnswerEvaluationOutcome {
        let normUser = normalizeContextualAnswer(userAnswer)
        guard !normUser.isEmpty else {
            let res: ReviewResultType = (isAfterReveal || hintLevel == .reveal) ? .revealed : .incorrect
            return AnswerEvaluationOutcome(
                resultType: res,
                errorType: .forgotten,
                normalizedUserAnswer: normUser
            )
        }

        let normExpected = normalizeContextualAnswer(expectedAnswer)
        let ukUsUser = normalizeUKUSSpelling(normUser)
        let ukUsExpected = normalizeUKUSSpelling(normExpected)

        let compactUser = normUser.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
        let compactExpected = normExpected.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
        let canUseSingleCompound = !normExpected.contains(" ")

        let isExactTargetMatch = (normUser == normExpected)
            || (ukUsUser == ukUsExpected)
            || (canUseSingleCompound && compactUser == compactExpected)

        if isExactTargetMatch {
            let result: ReviewResultType
            if isAfterReveal || hintLevel == .reveal {
                result = .correctAfterReveal
            } else if hintLevel != .none {
                result = .correctWithHint
            } else {
                result = .correctFirstTry
            }
            return AnswerEvaluationOutcome(
                resultType: result,
                errorType: .none,
                normalizedUserAnswer: normUser,
                matchedVariant: expectedAnswer
            )
        }

        // Kiểm tra biến thể thuộc chính từ mục tiêu vs đáp án thay thế hợp lệ của câu cloze
        let normalizedAccepted = acceptedAnswers
            .map { normalizeContextualAnswer($0) }
            .filter { !$0.isEmpty && $0 != normExpected }

        let targetRoot = normalizeUKUSSpelling(targetWord ?? expectedAnswer)
        let targetFormFamily: Set<String> = {
            var family: Set<String> = [normExpected, ukUsExpected, targetRoot]
            for base in [normExpected, ukUsExpected, targetRoot] {
                if base.hasPrefix("be ") {
                    family.insert(String(base.dropFirst(3)))
                }
                if base.hasPrefix("to ") {
                    family.insert(String(base.dropFirst(3)))
                }
            }
            for inf in knownInflections + acceptedAnswers {
                let normInf = normalizeContextualAnswer(inf)
                if !normInf.isEmpty {
                    family.insert(normInf)
                    family.insert(normalizeUKUSSpelling(normInf))
                }
            }
            return family
        }()

        if let altMatch = normalizedAccepted.first(where: { alt in
            alt == normUser
                || normalizeUKUSSpelling(alt) == ukUsUser
                || (!alt.contains(" ") && alt.replacingOccurrences(of: "-", with: "") == compactUser)
        }), targetFormFamily.contains(altMatch) || targetFormFamily.contains(normalizeUKUSSpelling(altMatch)) {
            let result: ReviewResultType
            if isAfterReveal || hintLevel == .reveal {
                result = .correctAfterReveal
            } else if hintLevel != .none {
                result = .correctWithHint
            } else {
                result = .correctFirstTry
            }
            return AnswerEvaluationOutcome(
                resultType: result,
                errorType: .none,
                normalizedUserAnswer: normUser,
                matchedVariant: altMatch
            )
        }

        let normalizedContextualAlts = contextualAlternatives
            .map { normalizeContextualAnswer($0) }
            .filter { !$0.isEmpty && $0 != normExpected }
        if let altOnly = normalizedContextualAlts.first(where: { alt in
            alt == normUser || normalizeUKUSSpelling(alt) == ukUsUser
        }) {
            return AnswerEvaluationOutcome(
                resultType: isAfterReveal ? .correctAfterReveal : .correctWithHint,
                errorType: .validAlternativeNotTarget,
                normalizedUserAnswer: normUser,
                matchedVariant: altOnly,
                isAcceptedAlternativeOnly: true,
                feedbackNote: "Cách dùng \"\(altOnly)\" hợp lý trong câu, nhưng từ mục tiêu cần nhớ là \"\(expectedAnswer)\"."
            )
        }

        // Phân biệt sai dạng từ (wrong word form) so với sai hoàn toàn
        let wrongFormMatch = knownInflections.first { inf in
            let normInf = normalizeContextualAnswer(inf)
            return !normInf.isEmpty && normInf == normUser && normInf != normExpected
        }
        if let wrongFormMatch {
            return AnswerEvaluationOutcome(
                resultType: .incorrect,
                errorType: .wrongWordForm,
                normalizedUserAnswer: normUser,
                matchedVariant: wrongFormMatch,
                feedbackNote: "Đúng gốc từ nhưng sai dạng ngữ pháp trong câu (cần \"\(expectedAnswer)\")."
            )
        }

        // Lỗi chính tả nhỏ (1 ký tự lệch cho từ >= 6 ký tự và không trùng từ khác trong tập nhiễu/phổ thông)
        let distractorSet = Set(commonDistractors.map { normalizeContextualAnswer($0) })
        if normExpected.count >= 6,
           !distractorSet.contains(normUser),
           !commonConfusableLexicon.contains(normUser),
           damerauLevenshteinDistance(normUser, normExpected) == 1 {
            return AnswerEvaluationOutcome(
                resultType: .incorrect,
                errorType: .minorTypo,
                normalizedUserAnswer: normUser,
                isMinorTypo: true,
                feedbackNote: "Bạn gõ nhầm nhẹ 1 ký tự — kiểm tra lại chính tả của \"\(expectedAnswer)\"."
            )
        }

        return AnswerEvaluationOutcome(
            resultType: .incorrect,
            errorType: .forgotten,
            normalizedUserAnswer: normUser
        )
    }

    /// Đánh giá lỗi đánh máy Damerau-Levenshtein để tách nhẹ 1 ký tự hoán đổi/sót phím khỏi quên từ thật sự.
    public static func damerauLevenshteinDistance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        let m = a.count
        let n = b.count
        if m == 0 { return n }
        if n == 0 { return m }
        if abs(m - n) > 2 { return abs(m - n) }

        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in 0...m { dp[i][0] = i }
        for j in 0...n { dp[0][j] = j }

        for i in 1...m {
            for j in 1...n {
                let cost = (a[i - 1] == b[j - 1]) ? 0 : 1
                var best = min(
                    dp[i - 1][j] + 1,
                    dp[i][j - 1] + 1,
                    dp[i - 1][j - 1] + cost
                )
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    best = min(best, dp[i - 2][j - 2] + 1)
                }
                dp[i][j] = best
            }
        }
        return dp[m][n]
    }

    private static let commonConfusableLexicon: Set<String> = [
        "house", "horse", "mouse", "mouth", "water", "later", "book", "look", "cook",
        "car", "cat", "can", "cap", "bar", "far", "war", "work", "word", "world",
        "affect", "effect", "adapt", "adopt", "advice", "advise", "accept", "except",
        "ensure", "insure", "assure", "personal", "personnel", "economic", "economical",
        "historic", "historical", "efficient", "effective", "principal", "principle",
        "stationary", "stationery", "compliment", "complement", "loose", "lose",
        "quiet", "quite", "desert", "dessert", "think", "thing", "thank", "share", "spare",
        "grade", "grace", "grape", "bill", "bell", "ball", "bull", "fill", "park", "part", "past"
    ]
}
