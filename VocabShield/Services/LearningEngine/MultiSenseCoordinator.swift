import Foundation
import SwiftData

/// Điều phối từ đa nghĩa (`Multi-Sense`) và đồng nhất tiến độ cùng một nghĩa giữa nhiều Collection (§12 & §20 Phase 3).
/// - Hai từ cùng mặt chữ nhưng khác nghĩa hoặc khác từ loại (`bank` ngân hàng vs `bank` bờ sông, `appointment` cuộc hẹn vs bổ nhiệm) có tiến độ ĐỘC LẬP.
/// - Cùng một từ, cùng một nghĩa xuất hiện trong nhiều Collection khác nhau được đồng nhất tiến độ khi ôn/học, vẫn giữ nguyên danh sách Collection.
public enum MultiSenseCoordinator {
    /// Quy chuẩn họ từ loại Anh/Việt để so sánh đa nghĩa chính xác.
    public static func normalizedPOSFamily(_ rawPOS: String) -> String {
        let low = rawPOS.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if low.contains("noun") || low.contains("danh từ") { return "noun" }
        if low.contains("verb") || low.contains("động từ") { return "verb" }
        if low.contains("adj") || low.contains("tính từ") { return "adj" }
        if low.contains("adv") || low.contains("trạng từ") { return "adv" }
        if low.contains("conj") || low.contains("liên từ") { return "conjunction" }
        if low.contains("prep") || low.contains("giới từ") { return "preposition" }
        if low.contains("idiom") || low.contains("thành ngữ") { return "idiom" }
        if low.contains("phrase") || low.contains("cụm") { return "phrase" }
        return low
    }

    /// Kiểm tra hai `VocabularyWord` có đại diện cho cùng một nghĩa hay không.
    public static func areSameSense(_ lhs: VocabularyWord, _ rhs: VocabularyWord) -> Bool {
        if lhs.id == rhs.id { return true }
        return matchesSense(
            existing: lhs,
            term: rhs.word,
            partOfSpeech: rhs.partOfSpeech,
            vietnameseMeaning: rhs.vietnameseMeaning,
            senseIdentifier: rhs.senseIdentifier
        )
    }

    /// So khớp một bản ghi có sẵn với cặp `(term, partOfSpeech, vietnameseMeaning, senseIdentifier)`.
    /// Tuyệt đối không gộp `bank` (ngân hàng) với `bank` (bờ sông) hay `appointment` (cuộc hẹn) với `appointment` (bổ nhiệm chức vụ).
    public static func matchesSense(
        existing: VocabularyWord,
        term: String,
        partOfSpeech: String,
        vietnameseMeaning: String,
        senseIdentifier: String?
    ) -> Bool {
        let existingTerm = normalizedTerm(existing.word)
        let incomingTerm = normalizedTerm(term)
        guard !existingTerm.isEmpty, existingTerm == incomingTerm else {
            return false
        }

        let existingSense = normalizedCuratedSenseID(existing.senseIdentifier)
        let incomingSense = normalizedCuratedSenseID(senseIdentifier)
        if let existingSense, let incomingSense {
            return existingSense == incomingSense
        }

        let posMatch = normalizedPOSFamily(existing.partOfSpeech) == normalizedPOSFamily(partOfSpeech)
        guard posMatch else { return false }

        return meaningsRepresentSameSense(existing.vietnameseMeaning, vietnameseMeaning)
    }

    /// Đồng bộ tiến độ SRS và hồ sơ 5 kỹ năng sang các bản ghi đồng nghĩa (cùng sense) ở Collection khác mà không làm mất `topics`.
    /// Sử dụng `#Predicate` nhắm đúng mặt chữ để giữ độ phức tạp O(1) trên kho 5.000 từ.
    @discardableResult
    public static func propagateProgressToSameSensePeers(from sourceWord: VocabularyWord) -> [VocabularyTopic] {
        guard let context = sourceWord.modelContext else { return [] }
        let rawTrimmed = sourceWord.word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawTrimmed.isEmpty else { return [] }

        let exact = rawTrimmed
        let lower = rawTrimmed.lowercased()
        let cap = lower.prefix(1).uppercased() + lower.dropFirst()
        let upper = rawTrimmed.uppercased()

        let descriptor = FetchDescriptor<VocabularyWord>(
            predicate: #Predicate<VocabularyWord> { candidate in
                candidate.word == exact || candidate.word == lower || candidate.word == cap || candidate.word == upper
            }
        )
        guard let candidates = try? context.fetch(descriptor), candidates.count > 1 else {
            return []
        }

        var affectedTopics: [VocabularyTopic] = []
        var seenTopicIDs = Set<UUID>()

        for peer in candidates where peer.id != sourceWord.id && areSameSense(sourceWord, peer) {
            peer.memoryLevelRaw = sourceWord.memoryLevelRaw
            peer.learningStatusRaw = sourceWord.learningStatusRaw
            peer.repetitionLevel = sourceWord.repetitionLevel
            peer.intervalDays = sourceWord.intervalDays
            peer.nextReviewAt = sourceWord.nextReviewAt
            peer.lastReviewedAt = sourceWord.lastReviewedAt
            peer.learnedAt = sourceWord.learnedAt
            peer.introducedAt = sourceWord.introducedAt
            peer.familiarizationStateRaw = sourceWord.familiarizationStateRaw
            peer.spacedRecallSuccessCount = sourceWord.spacedRecallSuccessCount
            peer.lastSpacedPromotionAt = sourceWord.lastSpacedPromotionAt
            peer.needsExtraReview = sourceWord.needsExtraReview
            peer.isMarkedNotRememberedInSession = sourceWord.isMarkedNotRememberedInSession
            peer.distinctRecallContextHashesRaw = sourceWord.distinctRecallContextHashesRaw
            peer.recentExampleHistoryRaw = sourceWord.recentExampleHistoryRaw
            peer.skillProfileJSON = sourceWord.skillProfileJSON
            peer.isMultipleChoicePassed = sourceWord.isMultipleChoicePassed
            peer.isWritingPassed = sourceWord.isWritingPassed
            peer.isSpeakingPassed = sourceWord.isSpeakingPassed
            peer.lapseCount = sourceWord.lapseCount
            peer.correctStreak = sourceWord.correctStreak

            for topic in peer.topics where seenTopicIDs.insert(topic.id).inserted {
                affectedTopics.append(topic)
            }
        }

        return affectedTopics
    }

    /// Gộp an toàn các bản sao trùng hoàn toàn cả mặt chữ + từ loại + nghĩa tiếng Việt ở nguồn từ cá nhân/mẫu,
    /// giữ nguyên phân tách cho mọi mục ForumFlash có `sourceID` riêng để bảo toàn đủ 5.000 mục từ chính thức.
    @MainActor
    @discardableResult
    public static func consolidateDuplicateSameSenseWords(
        in context: ModelContext,
        now: Date = Date()
    ) -> Int {
        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        let nonCatalog = allWords.filter { ($0.sourceName ?? "") != ForumFlashImporter.sourceName }
        let grouped = Dictionary(grouping: nonCatalog) { normalizedTerm($0.word) }

        var mergedCount = 0
        var updatedTopics: [VocabularyTopic] = []

        for (_, group) in grouped where group.count > 1 {
            var remaining = group
            while let primary = remaining.first {
                remaining.removeFirst()
                let sames = remaining.filter { areSameSense(primary, $0) }
                guard !sames.isEmpty else { continue }
                remaining.removeAll { candidate in sames.contains(where: { $0.id == candidate.id }) }

                var topicIDs = Set(primary.topics.map(\.id))
                for dup in sames {
                    for topic in dup.topics where topicIDs.insert(topic.id).inserted {
                        primary.topics.append(topic)
                        updatedTopics.append(topic)
                    }
                    if SRSEngine.levelRank(dup.memoryLevel) > SRSEngine.levelRank(primary.memoryLevel) {
                        primary.memoryLevelRaw = dup.memoryLevelRaw
                        primary.learningStatusRaw = dup.learningStatusRaw
                        primary.repetitionLevel = dup.repetitionLevel
                        primary.intervalDays = dup.intervalDays
                        primary.nextReviewAt = dup.nextReviewAt
                        primary.learnedAt = primary.learnedAt ?? dup.learnedAt
                        primary.lastReviewedAt = max(primary.lastReviewedAt ?? .distantPast, dup.lastReviewedAt ?? .distantPast)
                    }
                    if let dupProfile = dup.skillProfileJSON {
                        primary.skillProfileJSON = SkillTracker.mergeProfilesJSON(primary.skillProfileJSON, dupProfile)
                    }
                    for record in dup.reviewRecords {
                        record.word = primary
                        primary.reviewRecords.append(record)
                    }
                    dup.reviewRecords = []
                    dup.topics = []
                    context.delete(dup)
                    mergedCount += 1
                }
            }
        }

        if mergedCount > 0 {
            var seen = Set<UUID>()
            for topic in updatedTopics where seen.insert(topic.id).inserted {
                topic.recalculateCachedSummary(now: now)
            }
            try? context.save()
        }
        return mergedCount
    }

    /// Danh sách các từ đa nghĩa tiêu chuẩn cần gắn nhãn từ loại khi đặt câu hỏi để tránh nhầm nghĩa (`bank` vs `bank`, `book` danh/động từ...).
    public static let knownMultiSenseTerms: Set<String> = [
        "bank", "book", "appointment", "design", "bill", "share", "address", "yield", "shift", "stress", "charge", "record"
    ]

    public static func hasKnownMultipleSenses(forWord rawWord: String) -> Bool {
        knownMultiSenseTerms.contains(normalizedTerm(rawWord))
    }

    /// Gắn nhãn phân biệt từ loại ngắn gọn khi từ có nhiều nghĩa (`book (noun)` vs `book (verb)`).
    public static func disambiguatedPromptMeaning(
        for word: VocabularyWord,
        siblingSensesExist: Bool
    ) -> String {
        let baseMeaning = word.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        guard siblingSensesExist else { return baseMeaning }
        let pos = word.displayPartOfSpeech
        guard !pos.isEmpty else { return baseMeaning }
        if baseMeaning.lowercased().contains("(\(pos.lowercased()))") {
            return baseMeaning
        }
        return "\(baseMeaning) (\(pos))"
    }

    // MARK: - Helpers

    private static func normalizedCuratedSenseID(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !trimmed.isEmpty,
              !trimmed.hasPrefix("ff.") else {
            return nil
        }
        return trimmed
    }

    private static func normalizedTerm(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    private static func meaningsRepresentSameSense(_ lhs: String, _ rhs: String) -> Bool {
        func normalizeMeaning(_ s: String) -> String {
            s.trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .replacingOccurrences(of: "[,;/()]+", with: " ", options: .regularExpression)
                .split(whereSeparator: { $0.isWhitespace })
                .joined(separator: " ")
        }
        let a = normalizeMeaning(lhs)
        let b = normalizeMeaning(rhs)
        guard !a.isEmpty, !b.isEmpty else { return a == b }
        if a == b { return true }

        let aTokens = Set(a.split(separator: " ").map(String.init))
        let bTokens = Set(b.split(separator: " ").map(String.init))
        let intersection = aTokens.intersection(bTokens).count
        let smaller = min(aTokens.count, bTokens.count)
        guard smaller > 0 else { return false }
        return Double(intersection) / Double(smaller) >= 0.7
    }
}
