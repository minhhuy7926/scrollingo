import Foundation

/// Bộ trích xuất collocation chuẩn từ trường `pattern` của kho 5.000 từ ForumFlash và dữ liệu sẵn có (§20 Phase 3).
public enum CollocationExtractor {
    private static let placeholderTokens: Set<String> = [
        "n", "v", "v-ing", "ving", "v-ed", "ved", "vp2", "adj", "adv",
        "sth", "sb", "smth", "someone", "something", "a", "b", "c",
        "clause", "noun", "verb", "phrase", "infinitive", "to-v", "etc"
    ]

    private static let articles: Set<String> = ["a", "an", "the"]

    /// Trích xuất tối đa 3 collocation tiếng Anh sạch, tự nhiên từ `explicitCollocations` và `pattern`.
    /// Bỏ qua hoàn toàn ghi chú ngữ pháp tiếng Việt (`danh từ đếm được`, `thường bị động`, `viết tắt...`) và ký hiệu giữ chỗ (`+ N`, `+ sth`).
    public static func extractCollocations(
        term rawTerm: String,
        pattern rawPattern: String?,
        explicitCollocations: [String] = [],
        maxCount: Int = 3
    ) -> [String] {
        let cleanTerm = rawTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTerm.isEmpty, maxCount > 0 else { return [] }

        var results: [String] = []
        var seen = Set<String>()

        func appendIfValid(_ rawCandidate: String) {
            guard results.count < maxCount else { return }
            let trimmed = rawCandidate
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            guard !trimmed.isEmpty, trimmed.allSatisfy({ $0.isASCII }) else { return }

            let words = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard words.count >= 2 && words.count <= 6 else { return }
            guard trimmed.caseInsensitiveCompare(cleanTerm) != .orderedSame else { return }

            // Phải chứa từ/cụm mục tiêu (hoặc dạng chia số nhiều/động từ cơ bản) và ít nhất 1 từ thực nghĩa không phải mạo từ
            let lower = trimmed.lowercased()
            let termLower = cleanTerm.lowercased()
            guard containsTargetOrStem(in: lower, term: termLower) else { return }

            let partnerTokens = removeTermTokens(from: words, term: termLower)
                .filter { !articles.contains($0.lowercased()) }
            guard !partnerTokens.isEmpty else { return }

            // Không giữ mảnh ngữ pháp kết thúc bằng placeholder hoặc viết hoa 1 ký tự như N / A / B
            if let last = words.last, last.count == 1 && last.uppercased() == last {
                return
            }

            if seen.insert(lower).inserted {
                results.append(trimmed)
            }
        }

        for explicit in explicitCollocations {
            appendIfValid(explicit)
        }

        guard results.count < maxCount,
              let pattern = rawPattern?.trimmingCharacters(in: .whitespacesAndNewlines),
              !pattern.isEmpty else {
            return Array(results.prefix(maxCount))
        }

        let segments = pattern.components(separatedBy: ";")
        for segment in segments where results.count < maxCount {
            let trimmedSegment = segment.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedSegment.isEmpty else { continue }
            for candidate in parsePatternSegment(trimmedSegment, targetTerm: cleanTerm) {
                appendIfValid(candidate)
                if results.count >= maxCount { break }
            }
        }

        return Array(results.prefix(maxCount))
    }

    private static func parsePatternSegment(_ segment: String, targetTerm: String) -> [String] {
        // Kiểm tra mẫu có danh sách ví dụ trong ngoặc đi kèm `+ N (...)`, ví dụ: "urban + N (planning, poverty, growth)"
        var expandedByParens: [String] = []
        var baseSegment = segment
        if let openIdx = segment.firstIndex(of: "("),
           let closeIdx = segment.lastIndex(of: ")"),
           openIdx < closeIdx {
            let inside = String(segment[segment.index(after: openIdx)..<closeIdx])
            let before = String(segment[..<openIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
            baseSegment = before
            let parenItems = inside
                .components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && $0.allSatisfy({ $0.isASCII }) }

            if !parenItems.isEmpty && (before.range(of: #"\+\s*(N|noun|adj|adv)\b"#, options: [.regularExpression, .caseInsensitive]) != nil) {
                for nounExample in parenItems.prefix(3) {
                    let replaced = before.replacingOccurrences(
                        of: #"\+\s*(N|noun|adj|adv)\b"#,
                        with: "+ \(nounExample)",
                        options: [.regularExpression, .caseInsensitive]
                    )
                    expandedByParens.append(replaced)
                }
            }
        }

        let segmentsToExpand = expandedByParens.isEmpty ? [baseSegment] : expandedByParens
        var output: [String] = []

        for item in segmentsToExpand {
            guard item.allSatisfy({ $0.isASCII }) else { continue }
            let rawParts = item.components(separatedBy: "+")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard rawParts.count >= 2 else { continue }

            var slotVariants: [[String]] = []
            for part in rawParts {
                let low = part.lowercased()
                if placeholderTokens.contains(low) { continue }
                let slashParts = part.components(separatedBy: "/")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { sub in
                        let subLow = sub.lowercased()
                        return !sub.isEmpty
                            && sub.allSatisfy({ $0.isASCII })
                            && !placeholderTokens.contains(subLow)
                    }
                if slashParts.isEmpty { continue }
                slotVariants.append(Array(slashParts.prefix(3)))
            }

            guard slotVariants.count >= 2 else { continue }

            // Sinh tổ hợp tuyến tính giữ chi phí thấp (tối đa 4 biến thể mỗi segment)
            var built: [String] = [""]
            for variants in slotVariants {
                var nextBuilt: [String] = []
                for prefix in built {
                    for v in variants {
                        let candidate = prefix.isEmpty ? v : "\(prefix) \(v)"
                        nextBuilt.append(candidate)
                        if nextBuilt.count >= 6 { break }
                    }
                    if nextBuilt.count >= 6 { break }
                }
                built = nextBuilt
            }

            for candidate in built {
                let words = candidate.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                if words.count >= 3, let first = words.first, articles.contains(first.lowercased()) {
                    let withoutArticle = words.dropFirst().joined(separator: " ")
                    if containsTargetOrStem(in: withoutArticle.lowercased(), term: targetTerm.lowercased()) {
                        output.append(withoutArticle)
                        continue
                    }
                }
                output.append(candidate)
            }
        }

        return output
    }

    private static func containsTargetOrStem(in candidateLower: String, term termLower: String) -> Bool {
        if candidateLower.contains(termLower) {
            return true
        }
        let stem = termLower.hasSuffix("e") ? String(termLower.dropLast()) : termLower
        return stem.count >= 4 && candidateLower.contains(stem)
    }

    private static func removeTermTokens(from words: [String], term termLower: String) -> [String] {
        let termTokens = Set(termLower.split(whereSeparator: { $0.isWhitespace }).map(String.init))
        return words.filter { tok in
            let low = tok.lowercased().trimmingCharacters(in: .punctuationCharacters)
            return !termTokens.contains(low) && !(low.hasSuffix("s") && termTokens.contains(String(low.dropLast())))
        }
    }
}

public extension VocabularyWord {
    /// Toàn bộ cụm từ kết hợp (collocation) hiệu lực: ưu tiên `collocations` đã lưu, tự trích xuất từ `usagePattern` nếu thiếu.
    var effectiveCollocations: [String] {
        CollocationExtractor.extractCollocations(
            term: word,
            pattern: effectiveUsagePattern,
            explicitCollocations: collocations
        )
    }
}

/// Tạo bài tập luyện Collocation (ghép cụm kết hợp tự nhiên) dựa trên ngân hàng cụm từ thực tế của từ (§9 & §20).
public enum CollocationEngine {
    public static func canMakeCollocationExercise(for word: VocabularyWord) -> Bool {
        let candidates = ContextSelector.candidateSurfaceForms(for: word)
        return word.effectiveCollocations.contains { collocation in
            guard let matched = ContextSelector.findSingleClozeTarget(in: collocation, candidateForms: candidates),
                  let cloze = ContextSelector.generateSingleClozeSentence(sentence: collocation, surfaceForm: matched) else {
                return false
            }
            let remaining = cloze
                .replacingOccurrences(of: "[ ______ ]", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return !remaining.isEmpty
        }
    }

    public static func selectMatchingPOSDistractors(
        for word: VocabularyWord,
        poolWords: [VocabularyWord],
        limit: Int = 12,
        seed: UInt64 = 42
    ) -> [String] {
        let targetNorm = word.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let targetMultiWord = word.isMultiWordPhrase
        let targetPOS = MultiSenseCoordinator.normalizedPOSFamily(word.partOfSpeech)

        var samePOS: [VocabularyWord] = []
        var sameShape: [VocabularyWord] = []
        for candidate in poolWords {
            let candClean = candidate.word.trimmingCharacters(in: .whitespacesAndNewlines)
            let candNorm = candClean.lowercased()
            guard !candClean.isEmpty, candNorm != targetNorm else { continue }
            if MultiSenseCoordinator.normalizedPOSFamily(candidate.partOfSpeech) == targetPOS
                && candidate.isMultiWordPhrase == targetMultiWord {
                samePOS.append(candidate)
            } else if candidate.isMultiWordPhrase == targetMultiWord {
                sameShape.append(candidate)
            }
        }

        var rng = QuizEngine.SeededRandomNumberGenerator(seed: seed)
        let ordered = Array(samePOS.prefix(60)).shuffled(using: &rng) + Array(sameShape.prefix(40)).shuffled(using: &rng)
        var seen = Set<String>([targetNorm])
        var terms: [String] = []
        for item in ordered {
            let clean = item.word.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = clean.lowercased()
            if seen.insert(norm).inserted {
                terms.append(clean)
                if terms.count >= limit { break }
            }
        }
        return terms
    }

    public static func makeCollocationExerciseItem(
        for word: VocabularyWord,
        preferredDistractors: [String] = [],
        poolWords: [VocabularyWord] = [],
        poolEnglishTerms: [String] = [],
        seed: UInt64,
        isDueReviewItem: Bool = true
    ) -> ContextualExerciseItem? {
        let forms = ContextSelector.candidateSurfaceForms(for: word)
        var chosen: (collocation: String, matchedForm: String, cloze: String)? = nil

        for collocation in word.effectiveCollocations {
            if let matched = ContextSelector.findSingleClozeTarget(in: collocation, candidateForms: forms),
               let cloze = ContextSelector.generateSingleClozeSentence(sentence: collocation, surfaceForm: matched) {
                let partnerRemainder = cloze
                    .replacingOccurrences(of: "[ ______ ]", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !partnerRemainder.isEmpty {
                    chosen = (collocation, matched, cloze)
                    break
                }
            }
        }

        guard let chosen else { return nil }

        let smartDistractors = selectMatchingPOSDistractors(
            for: word,
            poolWords: poolWords,
            limit: 12,
            seed: seed
        )
        let mergedPreferred = smartDistractors + preferredDistractors.filter {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(word.word) != .orderedSame
        }
        let filteredPool = poolEnglishTerms.filter {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(word.word) != .orderedSame
        }

        let options = QuizEngine.generateEnglishContextOptions(
            for: chosen.matchedForm,
            preferredDistractors: mergedPreferred,
            poolTerms: filteredPool,
            seed: seed
        )
        let feedback = QuizEngine.resolveFeedbackSentences(
            for: word,
            primarySentence: nil,
            answerHighlight: chosen.matchedForm
        )

        return ContextualExerciseItem(
            wordID: word.id,
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            ipa: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            partOfSpeech: word.partOfSpeech,
            mode: .collocationChoice,
            promptTitle: "Chọn từ ghép thành cụm kết hợp (collocation) tự nhiên",
            questionDisplay: "\(chosen.cloze)\n(\(word.vietnameseMeaning))",
            clozeSentence: chosen.cloze,
            exampleTranslation: word.exampleTranslation,
            completedSentence: feedback.completed ?? chosen.collocation,
            completedSentenceTranslation: feedback.completedTranslation,
            highlightedAnswerInSentence: chosen.matchedForm,
            extraExampleSentence: feedback.extra,
            extraExampleTranslation: feedback.extraTranslation,
            usagePatternHint: word.effectiveUsagePattern,
            explanationHint: word.effectiveInSentenceExplanation,
            comparisonNote: word.effectiveUsageComparisonNote,
            inSentenceExplanation: word.effectiveInSentenceExplanation,
            expectedAnswer: chosen.matchedForm,
            acceptedAnswers: Array(Set([chosen.matchedForm, word.word] + word.acceptedAnswers)),
            multipleChoiceOptions: options,
            maskedHint: QuizEngine.generateMaskedHint(for: chosen.matchedForm),
            attemptNumber: 1,
            showVisualHint: false,
            isDueReviewItem: isDueReviewItem,
            exampleID: "colloc:\(word.effectiveSenseKey):\(ContextSelector.contextFingerprint(for: chosen.collocation).prefix(8))",
            contextFingerprint: ContextSelector.contextFingerprint(for: chosen.collocation),
            isNovelContext: true
        )
    }
}
