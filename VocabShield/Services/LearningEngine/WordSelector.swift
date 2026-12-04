import Foundation

/// Thành phần chọn từ thông minh cho Học mới & Ôn tập / Shield Quiz (§12 Learning Engine V2):
/// - Từ mới: CEFR A1 -> C2 (hoặc cấp chọn), round-robin Collection đang bật, giới hạn <= 1 liên từ/từ nối, tránh cụm đồng nghĩa sát nhau.
/// - Từ cũ: ưu tiên Đã đến hạn -> Mức quá hạn -> Lịch sử sai Active Recall -> Dùng gợi ý -> Lâu chưa gặp -> Luân phiên Collection (KHÔNG để CEFR chặn từ cấp cao đang quá hạn).
public enum WordSelector {
    public static func selectDueAndReviewWords(
        learnedWords: [VocabularyWord],
        activeCollections: [VocabularyTopic],
        count: Int,
        now: Date = Date(),
        includeSupplementaryIfNeeded: Bool = true
    ) -> (words: [VocabularyWord], dueCount: Int, supplementaryCount: Int, audit: CEFRDataAuditReport) {
        var seen = Set<UUID>()
        let uniqueLearned = learnedWords.filter { $0.memoryLevel != .newWord && seen.insert($0.id).inserted }
        let audit = VocabularyRecommendationEngine.auditCEFRLevels(words: uniqueLearned)
        guard count > 0, !uniqueLearned.isEmpty else {
            return ([], 0, 0, audit)
        }

        let orderedCollections = VocabularyRecommendationEngine.canonicalCollections(activeCollections)
        let collectionRankByID: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: orderedCollections.enumerated().map { ($0.element.id, $0.offset) }
        )
        let standaloneSlot = orderedCollections.count

        func primaryCollectionSlot(for word: VocabularyWord) -> Int {
            let matchingSlots = word.topics.compactMap { collectionRankByID[$0.id] }
            return matchingSlots.min() ?? standaloneSlot
        }

        func recallFailureAndTroubleScore(for word: VocabularyWord) -> Int {
            let extraFlag = word.isFlaggedForExtraReview ? 1_000_000 : 0
            let recallFails = (word.writingFailCount ?? 0) * 3
            let lapses = (word.lapseCount ?? 0) * 2
            let totalIncorrect = word.incorrectCount * 2
            return extraFlag + recallFails + lapses + totalIncorrect + word.hintUsageCount
        }

        func lastSeen(_ word: VocabularyWord) -> Date {
            word.lastReviewedAt ?? word.learnedAt ?? word.createdAt
        }

        func millis(_ date: Date) -> Int64 {
            Int64((date.timeIntervalSince1970 * 1000.0).rounded())
        }

        var pickedIDs = Set<UUID>()
        var dueSelected: [VocabularyWord] = []

        // 1. Nhóm đã đến hạn (`nextReviewAt <= now`): bỏ rào cản CEFR ở vòng ngoài để từ C1/B2 quá hạn lâu không bị chìm sau A1.
        let duePool = uniqueLearned.filter { $0.nextReviewAt <= now }
        if !duePool.isEmpty {
            let sortedDue = duePool.sorted { lhs, rhs in
                let lDue = millis(lhs.nextReviewAt)
                let rDue = millis(rhs.nextReviewAt)
                if lDue != rDue { return lDue < rDue }

                let lTrouble = recallFailureAndTroubleScore(for: lhs)
                let rTrouble = recallFailureAndTroubleScore(for: rhs)
                if lTrouble != rTrouble { return lTrouble > rTrouble }

                let lSeen = millis(lastSeen(lhs))
                let rSeen = millis(lastSeen(rhs))
                if lSeen != rSeen { return lSeen < rSeen }

                return lhs.id.uuidString < rhs.id.uuidString
            }

            // Nhóm các từ đồng hạng (cùng giờ hạn / troubleScore) để xoay vòng round-robin giữa các Collection
            var tieGroups: [[VocabularyWord]] = []
            for item in sortedDue {
                let dueBucket = millis(item.nextReviewAt) / 1_000 // gom theo giây để không trộn từ quá hạn khác giờ/phút
                let troubleKey = recallFailureAndTroubleScore(for: item)
                if let last = tieGroups.last?.first,
                   (millis(last.nextReviewAt) / 1_000) == dueBucket,
                   recallFailureAndTroubleScore(for: last) == troubleKey {
                    tieGroups[tieGroups.count - 1].append(item)
                } else {
                    tieGroups.append([item])
                }
            }

            for group in tieGroups {
                guard dueSelected.count < count else { break }
                let ordered = roundRobinByCollectionSlot(group, slotForWord: primaryCollectionSlot(for:))
                for candidate in ordered {
                    guard dueSelected.count < count else { break }
                    if pickedIDs.insert(candidate.id).inserted {
                        dueSelected.append(candidate)
                    }
                }
            }
        }

        // 2. Nhóm bổ sung (`nextReviewAt > now`): chỉ lấy khi nhóm đến hạn chưa đủ `count`, ưu tiên hay sai + lâu chưa gặp nhất.
        var supplementarySelected: [VocabularyWord] = []
        if includeSupplementaryIfNeeded && dueSelected.count < count {
            let notDuePool = uniqueLearned.filter { $0.nextReviewAt > now && !pickedIDs.contains($0.id) }
            let sortedSupp = notDuePool.sorted { lhs, rhs in
                let lFlag = lhs.isFlaggedForExtraReview ? 1 : 0
                let rFlag = rhs.isFlaggedForExtraReview ? 1 : 0
                if lFlag != rFlag { return lFlag > rFlag }

                let lSeen = millis(lastSeen(lhs))
                let rSeen = millis(lastSeen(rhs))
                if lSeen != rSeen { return lSeen < rSeen }

                let lTrouble = recallFailureAndTroubleScore(for: lhs)
                let rTrouble = recallFailureAndTroubleScore(for: rhs)
                if lTrouble != rTrouble { return lTrouble > rTrouble }

                return lhs.id.uuidString < rhs.id.uuidString
            }

            var tieGroups: [[VocabularyWord]] = []
            for item in sortedSupp {
                let seenBucket = millis(lastSeen(item)) / 60_000
                let troubleKey = recallFailureAndTroubleScore(for: item)
                if let last = tieGroups.last?.first,
                   (millis(lastSeen(last)) / 60_000) == seenBucket,
                   recallFailureAndTroubleScore(for: last) == troubleKey {
                    tieGroups[tieGroups.count - 1].append(item)
                } else {
                    tieGroups.append([item])
                }
            }

            for group in tieGroups {
                guard (dueSelected.count + supplementarySelected.count) < count else { break }
                let ordered = roundRobinByCollectionSlot(group, slotForWord: primaryCollectionSlot(for:))
                for candidate in ordered {
                    guard (dueSelected.count + supplementarySelected.count) < count else { break }
                    if pickedIDs.insert(candidate.id).inserted {
                        supplementarySelected.append(candidate)
                    }
                }
            }
        }

        return (dueSelected + supplementarySelected, dueSelected.count, supplementarySelected.count, audit)
    }

    public static func roundRobinByCollectionSlot(
        _ words: [VocabularyWord],
        slotForWord: (VocabularyWord) -> Int
    ) -> [VocabularyWord] {
        guard words.count > 1 else { return words }
        var bucketsBySlot: [Int: [VocabularyWord]] = [:]
        for w in words {
            bucketsBySlot[slotForWord(w), default: []].append(w)
        }
        let sortedSlots = bucketsBySlot.keys.sorted()
        let orderedBuckets: [[VocabularyWord]] = sortedSlots.map { slot in
            (bucketsBySlot[slot] ?? []).sorted { $0.id.uuidString < $1.id.uuidString }
        }
        var cursors = [Int](repeating: 0, count: orderedBuckets.count)
        var result: [VocabularyWord] = []
        result.reserveCapacity(words.count)

        while result.count < words.count {
            var progressed = false
            for idx in orderedBuckets.indices where cursors[idx] < orderedBuckets[idx].count {
                result.append(orderedBuckets[idx][cursors[idx]])
                cursors[idx] += 1
                progressed = true
            }
            if !progressed { break }
        }
        return result
    }

    /// Cân bằng danh sách từ mới trong một phiên (§12 Smart Word Selection):
    /// - Giới hạn tối đa `maxConjunctions` liên từ / từ nối (mặc định 1) nếu còn từ nội dung thay thế.
    /// - Tránh chọn 2 từ có nghĩa tiếng Việt quá giống nhau trong cùng một phiên khi còn ứng viên khác.
    public static func balanceNewWordBatch(
        _ candidates: [VocabularyWord],
        count: Int,
        maxConjunctions: Int = 1
    ) -> [VocabularyWord] {
        guard count > 0, !candidates.isEmpty else { return [] }
        guard candidates.count > 1 else { return Array(candidates.prefix(count)) }

        var selected: [VocabularyWord] = []
        var deferred: [VocabularyWord] = []
        var pickedIDs = Set<UUID>()
        var seenMeanings = Set<String>()
        var conjunctionCount = 0

        for word in candidates {
            guard selected.count < count else { break }
            guard !pickedIDs.contains(word.id) else { continue }

            let isConn = isConjunctionOrLinker(word)
            let normMeaning = normalizedMeaningKey(word.vietnameseMeaning)
            let hasDuplicateMeaning = normMeaning.count >= 5 && seenMeanings.contains(normMeaning)

            if (isConn && conjunctionCount >= maxConjunctions) || hasDuplicateMeaning {
                deferred.append(word)
                continue
            }

            pickedIDs.insert(word.id)
            selected.append(word)
            if isConn { conjunctionCount += 1 }
            if normMeaning.count >= 5 { seenMeanings.insert(normMeaning) }
        }

        if selected.count < count {
            for fallback in deferred where selected.count < count {
                if pickedIDs.insert(fallback.id).inserted {
                    selected.append(fallback)
                }
            }
        }
        return selected
    }

    public static func isConjunctionOrLinker(_ word: VocabularyWord) -> Bool {
        let pos = word.partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return pos.contains("conjunction") || pos.contains("liên từ") || pos.contains("từ nối")
    }

    private static func normalizedMeaningKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .components(separatedBy: CharacterSet.punctuationCharacters)
            .joined()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}
