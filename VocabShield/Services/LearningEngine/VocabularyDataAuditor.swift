import Foundation

/// Kết quả kiểm định chất lượng dữ liệu từ vựng, câu ví dụ, bản dịch và khả năng tạo câu cloze (§7).
public struct VocabularyDataAuditSummary: Sendable, Equatable {
    public let totalWordsAudited: Int
    public let totalExamplesAudited: Int
    public let exactDuplicateSentencesCount: Int
    public let nearDuplicatePairsCount: Int
    public let missingTranslationCount: Int
    public let shortSentenceCount: Int
    public let multiTargetClozeCollisionCount: Int
    public let unmatchedClozeTargetCount: Int
    public let sampleIssues: [String]

    public init(
        totalWordsAudited: Int,
        totalExamplesAudited: Int,
        exactDuplicateSentencesCount: Int,
        nearDuplicatePairsCount: Int,
        missingTranslationCount: Int,
        shortSentenceCount: Int,
        multiTargetClozeCollisionCount: Int,
        unmatchedClozeTargetCount: Int,
        sampleIssues: [String]
    ) {
        self.totalWordsAudited = totalWordsAudited
        self.totalExamplesAudited = totalExamplesAudited
        self.exactDuplicateSentencesCount = exactDuplicateSentencesCount
        self.nearDuplicatePairsCount = nearDuplicatePairsCount
        self.missingTranslationCount = missingTranslationCount
        self.shortSentenceCount = shortSentenceCount
        self.multiTargetClozeCollisionCount = multiTargetClozeCollisionCount
        self.unmatchedClozeTargetCount = unmatchedClozeTargetCount
        self.sampleIssues = sampleIssues
    }
}

/// Công cụ kiểm tra dữ liệu từ vựng có thể tái sử dụng trong app & bộ test (§7).
public enum VocabularyDataAuditor {
    public static func auditWords(
        _ words: [VocabularyWord],
        checkNearDuplicatesWithinWord: Bool = true,
        sampleLimit: Int = 25
    ) -> VocabularyDataAuditSummary {
        var totalExamples = 0
        var exactDuplicates = 0
        var nearDuplicates = 0
        var missingTranslations = 0
        var shortSentences = 0
        var multiTargetCollisions = 0
        var unmatchedCloze = 0
        var issues: [String] = []

        var seenGlobalByFingerprint: [String: String] = [:]

        func recordIssue(_ message: String) {
            if issues.count < sampleLimit {
                issues.append(message)
            }
        }

        for word in words {
            let bank = ContextSelector.exampleBank(for: word)
            let forms = ContextSelector.candidateSurfaceForms(for: word)

            // Kiểm tra trùng câu ngay trong raw sentences của word
            let rawSentences = word.englishExamples
            var rawSeen = Set<String>()
            for sent in rawSentences {
                let fp = ContextSelector.contextFingerprint(for: sent)
                if !rawSeen.insert(fp).inserted {
                    exactDuplicates += 1
                    recordIssue("Duplicate in word '\(word.word)': \(sent)")
                }
            }

            if checkNearDuplicatesWithinWord && bank.count > 1 {
                for i in 0..<(bank.count - 1) {
                    for j in (i + 1)..<bank.count {
                        let sim = ContextSelector.jaccardSimilarity(bank[i].sentence, bank[j].sentence)
                        if sim >= 0.85 {
                            nearDuplicates += 1
                            recordIssue("Near-duplicate in '\(word.word)': \(bank[i].sentence) ~ \(bank[j].sentence)")
                        }
                    }
                }
            }

            for item in bank {
                totalExamples += 1
                if let prevWord = seenGlobalByFingerprint[item.contextFingerprint],
                   prevWord.caseInsensitiveCompare(word.word) != .orderedSame {
                    exactDuplicates += 1
                    recordIssue("Cross-word duplicate ('\(prevWord)' & '\(word.word)'): \(item.sentence)")
                } else {
                    seenGlobalByFingerprint[item.contextFingerprint] = word.word
                }

                if item.vietnameseTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    missingTranslations += 1
                }

                let tokenCount = item.sentence
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }
                    .count
                if tokenCount < 5 {
                    shortSentences += 1
                    recordIssue("Short sentence (<5w) for '\(word.word)': \(item.sentence)")
                }

                let matchCount = countMatches(in: item.sentence, candidateForms: forms)
                if matchCount > 1 {
                    multiTargetCollisions += 1
                    recordIssue("Multi-target cloze (\(matchCount) matches) for '\(word.word)': \(item.sentence)")
                } else if matchCount == 0 {
                    unmatchedCloze += 1
                }
            }
        }

        return VocabularyDataAuditSummary(
            totalWordsAudited: words.count,
            totalExamplesAudited: totalExamples,
            exactDuplicateSentencesCount: exactDuplicates,
            nearDuplicatePairsCount: nearDuplicates,
            missingTranslationCount: missingTranslations,
            shortSentenceCount: shortSentences,
            multiTargetClozeCollisionCount: multiTargetCollisions,
            unmatchedClozeTargetCount: unmatchedCloze,
            sampleIssues: issues
        )
    }

    private static func countMatches(in sentence: String, candidateForms: [String]) -> Int {
        for form in candidateForms {
            let trimmed = form.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let pattern = "(?<![A-Za-z0-9])" + NSRegularExpression.escapedPattern(for: trimmed) + "(?![A-Za-z0-9])"
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                let matches = regex.matches(in: sentence, range: NSRange(sentence.startIndex..., in: sentence))
                if !matches.isEmpty {
                    return matches.count
                }
            }
        }
        return 0
    }
}
