import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("Learning Engine V2 — Phase 3 Advanced Learning & FSRS Tests")
struct LearningEngineV2Phase3Tests {

    private func makeUTCDate(year: Int, month: Int, day: Int, hour: Int = 9) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test("P3-T01: Extended Example Bank supplies >= 4 distinct single-cloze contexts & passes VocabularyDataAuditor with 0 defects")
    @MainActor
    func testP3_01_extendedExampleBankQualityAndMultiContextRotation() {
        let probeSpecs: [(word: String, pos: String, meaning: String)] = [
            ("mitigate", "Động từ", "giảm nhẹ, làm dịu bớt"),
            ("urbanisation", "Danh từ", "đô thị hóa"),
            ("public health", "Cụm danh từ", "y tế công cộng"),
            ("bank", "noun", "ngân hàng"),
            ("appointment", "noun", "cuộc hẹn"),
            ("appointment", "noun", "sự bổ nhiệm chức vụ"),
            ("address", "verb", "giải quyết vấn đề"),
            ("yield", "noun", "sản lượng, lợi suất")
        ]

        for spec in probeSpecs {
            let word = VocabularyWord(
                word: spec.word,
                partOfSpeech: spec.pos,
                ipa: "",
                vietnameseMeaning: spec.meaning
            )
            let bank = ContextSelector.exampleBank(for: word)
            let clozeReady = bank.filter(\.hasSingleUnambiguousClozeBlank)
            #expect(bank.count >= 4, "Expected >= 4 examples for \(spec.word) (\(spec.meaning)), got \(bank.count)")
            #expect(clozeReady.count >= 3, "Expected >= 3 cloze-valid examples for \(spec.word) (\(spec.meaning)), got \(clozeReady.count)")

            let summary = VocabularyDataAuditor.auditWords([word])
            #expect(summary.exactDuplicateSentencesCount == 0, "Duplicates found in \(spec.word)")
            #expect(summary.shortSentenceCount == 0, "Short sentences found in \(spec.word)")
            #expect(summary.multiTargetClozeCollisionCount == 0, "Multi-target cloze found in \(spec.word): \(summary.sampleIssues)")
        }

        // Kiểm chứng toàn bộ ExtendedExampleBank không chứa câu ngắn (<5w) hay câu đa đích khi gắn với từ khóa của chính nó
        var uniqueAuditWords: [VocabularyWord] = []
        for (key, entries) in ExtendedExampleBank.entriesByKey {
            let parts = key.split(separator: "|").map(String.init)
            let term = parts.first ?? key
            let pos = (parts.count > 1 && (parts[1] == "verb" || parts[1] == "noun")) ? parts[1] : "noun"
            let meaning = parts.count > 1 ? parts[1] : "nghĩa mẫu"
            let w = VocabularyWord(word: term, partOfSpeech: pos, ipa: "", vietnameseMeaning: meaning)
            if let first = entries.first {
                w.exampleSentence = first.sentence
                w.exampleTranslation = first.translation
            }
            if key.contains("|") {
                // Giữ mỗi key thành từng nhóm riêng để kiểm định nội bộ từng sense
                let s = VocabularyDataAuditor.auditWords([w])
                #expect(s.exactDuplicateSentencesCount == 0, "Issue in \(key): \(s.sampleIssues)")
                #expect(s.shortSentenceCount == 0, "Short sentence in \(key): \(s.sampleIssues)")
                #expect(s.multiTargetClozeCollisionCount == 0, "Multi-target in \(key): \(s.sampleIssues)")
            } else {
                uniqueAuditWords.append(w)
            }
        }
        let batchSummary = VocabularyDataAuditor.auditWords(uniqueAuditWords)
        #expect(batchSummary.exactDuplicateSentencesCount == 0, "Cross-word duplicates in ExtendedExampleBank: \(batchSummary.sampleIssues)")
        #expect(batchSummary.shortSentenceCount == 0, "Short sentences in ExtendedExampleBank: \(batchSummary.sampleIssues)")
        #expect(batchSummary.multiTargetClozeCollisionCount == 0, "Multi-target cloze in ExtendedExampleBank: \(batchSummary.sampleIssues)")
    }

    @Test("P3-T02: CollocationExtractor enriches > 3,500 ForumFlash words cleanly without violating CEFR == nil invariant")
    @MainActor
    func testP3_02_collocationExtractionAcross5000ForumFlashWords() throws {
        let discovery = ForumFlashImporter.discoverSpecs()
        let prepared = ForumFlashImporter.prepareParsedFiles(discovery: discovery)
        #expect(prepared.parsedFiles.count == 25)

        var extractedWordCount = 0
        var dirtyVietnameseCount = 0
        let forbiddenVietnameseTokens = ["danh từ", "động từ", "tính từ", "đếm được", "viết tắt", "số người", "số liệu"]

        for bundle in prepared.parsedFiles {
            for row in bundle.rows {
                let collocations = CollocationExtractor.extractCollocations(term: row.term, pattern: row.pattern)
                if !collocations.isEmpty {
                    extractedWordCount += 1
                    for collocation in collocations {
                        let low = collocation.lowercased()
                        if forbiddenVietnameseTokens.contains(where: { low.contains($0) }) || !collocation.allSatisfy({ $0.isASCII }) {
                            dirtyVietnameseCount += 1
                        }
                    }
                }
            }
        }

        #expect(extractedWordCount > 3_500, "Expected > 3,500 enriched collocation rows, got \(extractedWordCount)")
        #expect(dirtyVietnameseCount == 0, "Found \(dirtyVietnameseCount) collocations with Vietnamese/meta labels")

        // Kiểm chứng ForumFlashImporter tự nạp collocationsRaw nhưng vẫn giữ nguyên 5,000 từ & cefrLevel == nil
        let db = DatabaseService(inMemory: true)
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: db.mainContext)
        #expect(report.insertedWordsCount == 5_000)

        let ffWords = try db.mainContext.fetch(FetchDescriptor<VocabularyWord>())
            .filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(ffWords.count == 5_000)
        #expect(ffWords.allSatisfy { $0.cefrLevel == nil })

        let urb = try #require(ffWords.first(where: { $0.word.lowercased() == "urbanisation" }))
        #expect(!urb.effectiveCollocations.isEmpty)
        #expect(urb.effectiveCollocations.contains { $0.lowercased().contains("urbanisation") })
    }

    @Test("P3-T03: Collocation exercise selects targeted skill (Context Usage only) and preserves New Word promotion gates")
    @MainActor
    func testP3_03_collocationExerciseAndTargetedSkillUpdate() {
        let newWord = VocabularyWord(
            word: "urbanisation",
            partOfSpeech: "Danh từ",
            ipa: "",
            vietnameseMeaning: "đô thị hóa",
            usagePattern: "danh từ không đếm được; rapid/unplanned + urbanisation"
        )
        let distractor1 = VocabularyWord(word: "infrastructure", partOfSpeech: "Danh từ", ipa: "", vietnameseMeaning: "cơ sở hạ tầng")
        let distractor2 = VocabularyWord(word: "congestion", partOfSpeech: "Danh từ", ipa: "", vietnameseMeaning: "ùn tắc")
        let distractor3 = VocabularyWord(word: "legislation", partOfSpeech: "Danh từ", ipa: "", vietnameseMeaning: "pháp luật")
        let pool = [newWord, distractor1, distractor2, distractor3]

        let item = CollocationEngine.makeCollocationExerciseItem(
            for: newWord,
            poolWords: pool,
            poolEnglishTerms: pool.map(\.word),
            seed: 91,
            isDueReviewItem: false
        )
        #expect(item != nil)
        #expect(item?.mode == .collocationChoice)
        #expect(item?.multipleChoiceOptions.count == 4)
        #expect(item?.clozeSentence?.contains("[ ______ ]") == true)
        #expect(item?.multipleChoiceOptions.contains("urbanisation") == true)

        // New Word làm đúng câu ghép collocation không tự lên Familiar
        let engine = SRSEngine()
        let outcomeNew = engine.applyLearningAttempt(
            to: newWord,
            exerciseKind: .collocationChoice,
            result: .correctFirstTry,
            userResponse: "urbanisation"
        )
        #expect(outcomeNew.newLevel == .newWord)
        #expect(newWord.skillProfile.contextUsage.isAssessed == true)
        #expect(newWord.skillProfile.recognition.isAssessed == false)
        #expect(newWord.skillProfile.pronunciation.isAssessed == false)

        // Từ đã học chưa đánh giá Context Usage ở slotIndex 2 được ExerciseSelector chọn .collocationChoice
        let familiarWord = VocabularyWord(
            word: "deadline",
            partOfSpeech: "Danh từ",
            ipa: "",
            vietnameseMeaning: "hạn chót",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            intervalDays: 1,
            usagePattern: "meet/miss + a deadline"
        )
        familiarWord.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
        #expect(ExerciseSelector.selectAdaptiveReviewMode(for: familiarWord, slotIndex: 2, hasAudio: false) == .collocationChoice)
    }

    @Test("P3-T04: Multi-sense words isolate SRS progress while same-sense peers sync across Collections")
    @MainActor
    func testP3_04_multiSenseIsolationAndSameSenseConsolidation() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let financeCol = VocabularyTopic(name: "Finance", iconName: "banknote", colorHex: "16A34A", isEnabled: true, isInMyLibrary: true)
        let natureCol = VocabularyTopic(name: "Nature", iconName: "leaf", colorHex: "0EA5E9", isEnabled: true, isInMyLibrary: true)
        context.insert(financeCol)
        context.insert(natureCol)

        let bankSenses = SampleVocabularySeeder.builtInSenses(for: "bank")
        #expect(bankSenses.count >= 2)
        let moneySense = try #require(bankSenses.first { $0.senseIdentifier == "bank.noun.money" })
        let riverSense = try #require(bankSenses.first { $0.senseIdentifier == "bank.noun.river" })

        var itemMoney = SampleVocabularySeeder.BulkWordSuggestionItem(term: "bank", senses: bankSenses)
        itemMoney.selectedSenseIndex = bankSenses.firstIndex(of: moneySense) ?? 0
        var itemRiver = SampleVocabularySeeder.BulkWordSuggestionItem(term: "bank", senses: bankSenses)
        itemRiver.selectedSenseIndex = bankSenses.firstIndex(of: riverSense) ?? 1

        _ = SampleVocabularySeeder.saveBulkSuggestions([itemMoney], to: financeCol, topicTags: [], context: context)
        _ = SampleVocabularySeeder.saveBulkSuggestions([itemRiver], to: natureCol, topicTags: [], context: context)

        let savedBanks = try context.fetch(FetchDescriptor<VocabularyWord>()).filter { $0.word.lowercased() == "bank" }
        #expect(savedBanks.count == 2)
        let bankMoney = try #require(savedBanks.first { $0.senseIdentifier == "bank.noun.money" })
        let bankRiver = try #require(savedBanks.first { $0.senseIdentifier == "bank.noun.river" })

        // Nâng cấp bank (ngân hàng) lên Familiar & Solid -> bank (bờ sông) PHẢI giữ nguyên New Word
        let engine = SRSEngine()
        let d0 = makeUTCDate(year: 2026, month: 11, day: 1)
        let d1 = makeUTCDate(year: 2026, month: 11, day: 2)
        _ = engine.applyLearningAttempt(to: bankMoney, exerciseKind: .recallTyping, result: .correctFirstTry, at: d0)
        _ = engine.applyLearningAttempt(to: bankMoney, exerciseKind: .recallCloze, result: .correctFirstTry, at: d1)
        try context.save()

        #expect(bankMoney.memoryLevel == .solid)
        #expect(bankRiver.memoryLevel == .newWord)

        // Cùng một nghĩa xuất hiện ở 2 bản ghi giữa 2 Collection -> đồng bộ tiến độ sang peer
        let peer1 = VocabularyWord(
            word: "sustainable",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "bền vững",
            senseIdentifier: "sustainable.adj.1",
            topics: [financeCol]
        )
        let peer2 = VocabularyWord(
            word: "sustainable",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "bền vững",
            senseIdentifier: "sustainable.adj.1",
            topics: [natureCol]
        )
        context.insert(peer1)
        context.insert(peer2)
        try context.save()

        _ = engine.applyLearningAttempt(to: peer1, exerciseKind: .recallTyping, result: .correctFirstTry, at: d0)
        #expect(peer1.memoryLevel == .familiar)
        #expect(peer2.memoryLevel == .familiar)
        #expect(peer2.topics.contains(where: { $0.id == natureCol.id }))
        #expect(peer1.topics.contains(where: { $0.id == financeCol.id }))
    }

    @Test("P3-T05: 5,000-word pool selection & smart homograph-safe distractors execute well under budget")
    @MainActor
    func testP3_05_fiveThousandWordOptimizationAndHomographSafeDistractors() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.insertedWordsCount == 5_000)

        let topics = try context.fetch(FetchDescriptor<VocabularyTopic>())
            .filter { $0.isForumFlashCollection }
            .sorted { $0.name < $1.name }
        for t in topics.prefix(5) {
            t.isInMyLibrary = true
            t.isEnabled = true
        }
        try context.save()

        let start = Date()
        let selection = QuizEngine.fetchWordsForCombinedSession(
            context: context,
            maxNewCount: SessionPlanner.defaultCombinedNewWordsCount,
            maxDueReviewCount: SessionPlanner.defaultCombinedDueReviewCount,
            includeSupplementaryLearnedIfNeeded: false
        )
        let allFFWords = try context.fetch(FetchDescriptor<VocabularyWord>())
        let planned = SessionPlanner.buildCombinedSessionQueue(
            newWords: selection.newWords,
            dueReviewWords: selection.dueReviewWords,
            allPoolWords: allFFWords,
            hasAudio: false,
            seed: 42
        )
        let elapsed = Date().timeIntervalSince(start)

        #expect(selection.newWords.count == 3)
        #expect(!planned.queue.isEmpty)
        #expect(elapsed < 1.5, "5,000-word combined selection + planning took \(elapsed)s")

        // Đảm bảo smart distractors loại bỏ hoàn toàn từ trùng mặt chữ (homograph)
        let bankWord = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "ngân hàng")
        let homographBank = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "bờ sông")
        let poolWithHomograph = [homographBank] + Array(allFFWords.prefix(150))
        let distractors = QuizEngine.selectSmartDistractorTerms(
            for: bankWord,
            poolWords: poolWithHomograph,
            limit: 12,
            seed: 19
        )
        #expect(!distractors.contains(where: { $0.caseInsensitiveCompare("bank") == .orderedSame }))
    }

    @Test("P3-T06: FSRSScheduler grows stability monotonically & enforces all Learning Engine V2 safety gates")
    @MainActor
    func testP3_06_fsrsSchedulerCoreEquationsAndV2Guardrails() {
        let fsrsEngine = SRSEngine(scheduler: FSRSScheduler())
        let word = VocabularyWord(
            word: "mitigate",
            partOfSpeech: "verb",
            ipa: "/ˈmɪt.ɪ.ɡeɪt/",
            vietnameseMeaning: "giảm nhẹ"
        )
        let day0 = makeUTCDate(year: 2026, month: 11, day: 1)

        // 1. Multiple Choice không nâng New Word -> Familiar
        let mc = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recognitionMeaning,
            result: .correctFirstTry,
            at: day0,
            sessionID: UUID()
        )
        #expect(mc.newLevel == .newWord)

        // 2. Active Recall độc lập nâng New Word -> Familiar (interval 1 ngày)
        let r1 = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            at: day0,
            sessionID: UUID(),
            contextFingerprint: "ctx_env_1"
        )
        #expect(r1.newLevel == .familiar)
        #expect(word.intervalDays == 1)
        let firstDue = word.nextReviewAt

        // 3. Ôn sớm (Extra Practice trước hạn) KHÔNG tăng interval hay đẩy nextReviewAt
        let early = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: .correctFirstTry,
            timeTakenSeconds: 2.0,
            at: day0.addingTimeInterval(3600 * 4),
            sessionID: UUID(),
            contextFingerprint: "ctx_early"
        )
        #expect(early.newLevel == .familiar)
        #expect(word.intervalDays == 1)
        #expect(word.nextReviewAt == firstDue)

        // 4. Lịch ôn đến hạn nối tiếp -> Stability & Interval tăng đơn điệu, đạt Mastered khi đủ ngữ cảnh
        let day1 = Calendar.current.date(byAdding: .day, value: 1, to: day0)!
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            timeTakenSeconds: 4.5,
            at: day1,
            sessionID: UUID(),
            contextFingerprint: "ctx_eco_2"
        )
        let interval1 = word.intervalDays
        let state1 = FSRSScheduler.reconstructState(for: word, asOf: day1)!
        #expect(word.memoryLevel == .solid)
        #expect(interval1 >= 2)

        let nextDue2 = word.nextReviewAt
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: .correctFirstTry,
            timeTakenSeconds: 4.0,
            at: nextDue2,
            sessionID: UUID(),
            contextFingerprint: "ctx_city_3"
        )
        let interval2 = word.intervalDays
        let state2 = FSRSScheduler.reconstructState(for: word, asOf: nextDue2)!
        #expect(state2.stability > state1.stability)
        #expect(interval2 > interval1)

        let nextDue3 = word.nextReviewAt
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .listeningDictation,
            result: .correctFirstTry,
            timeTakenSeconds: 4.0,
            at: nextDue3,
            sessionID: UUID(),
            contextFingerprint: "ctx_health_4"
        )
        let interval3 = word.intervalDays
        let state3 = FSRSScheduler.reconstructState(for: word, asOf: nextDue3)!
        #expect(state3.stability > state2.stability)
        #expect(interval3 > interval2)
        #expect(word.memoryLevel == .mastered)

        // 5. Lỗi đánh máy nhẹ 1 ký tự (.minorTypo) không làm rớt Mastered và không tăng lapseCount
        let lapsesBeforeTypo = word.lapseCount ?? 0
        let typoSession = UUID()
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: .incorrect,
            at: word.nextReviewAt,
            sessionID: typoSession,
            errorType: .minorTypo
        )
        #expect(word.memoryLevel == .mastered)
        #expect((word.lapseCount ?? 0) == lapsesBeforeTypo)

        // 6. Quên thật trong cùng 1 session chỉ hạ tối đa 1 bậc (Mastered -> Solid) + eventKey idempotency
        let failSession = UUID()
        let dupKey = "fsrs-fail-1"
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: .incorrect,
            at: word.nextReviewAt,
            sessionID: failSession,
            eventKey: dupKey,
            errorType: .forgotten
        )
        #expect(word.memoryLevel == .solid)
        let recordsAfterFail1 = word.reviewRecords.count

        // Retry cùng eventKey bị chặn idempotent; sai lần 2 trong cùng session không tụt thêm xuống Familiar
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: .incorrect,
            at: word.nextReviewAt.addingTimeInterval(30),
            sessionID: failSession,
            eventKey: dupKey,
            errorType: .forgotten
        )
        #expect(word.reviewRecords.count == recordsAfterFail1)
        _ = fsrsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: .incorrect,
            at: word.nextReviewAt.addingTimeInterval(60),
            sessionID: failSession,
            eventKey: "fsrs-fail-2",
            errorType: .forgotten
        )
        #expect(word.memoryLevel == .solid)
    }

    @Test("P3-T07: FSRSExperimentComparator reports readiness accurately & default SRSEngine retains IntervalLadderScheduler")
    @MainActor
    func testP3_07_fsrsExperimentComparatorAndDefaultSchedulerPreservation() {
        let defaultEngine = SRSEngine()
        #expect(defaultEngine.scheduler is IntervalLadderScheduler)

        let baseDate = makeUTCDate(year: 2026, month: 11, day: 1)

        // Trường hợp ít dữ liệu (< 20 scheduled recall reviews) -> chưa sẵn sàng chuyển đổi
        let singleWord = VocabularyWord(word: "clarify", partOfSpeech: "verb", ipa: "", vietnameseMeaning: "làm rõ")
        _ = defaultEngine.applyLearningAttempt(
            to: singleWord,
            exerciseKind: .recallTyping,
            result: .correctFirstTry,
            at: baseDate
        )
        let sparseReport = FSRSExperimentComparator.evaluateCorpus(words: [singleWord], asOf: baseDate.addingTimeInterval(86400))
        #expect(sparseReport.evaluatedWordsCount == 1)
        #expect(sparseReport.scheduledRecallReviewsCount == 1)
        #expect(sparseReport.isReadyForSwitchover == false)

        // Trường hợp đủ dữ liệu (>= 5 từ, >= 20 lượt Active Recall đến hạn)
        var corpus: [VocabularyWord] = []
        for idx in 1...6 {
            let w = VocabularyWord(word: "term\(idx)", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "thuật ngữ \(idx)")
            var t = baseDate
            for step in 0..<4 {
                _ = defaultEngine.applyLearningAttempt(
                    to: w,
                    exerciseKind: .recallCloze,
                    result: .correctFirstTry,
                    at: t,
                    contextFingerprint: "c\(idx)_\(step)"
                )
                t = Calendar.current.date(byAdding: .day, value: max(1, w.intervalDays), to: t)!
            }
            corpus.append(w)
        }

        let evalDate = makeUTCDate(year: 2026, month: 11, day: 25)
        let readyReport = FSRSExperimentComparator.evaluateCorpus(words: corpus, asOf: evalDate)
        #expect(readyReport.evaluatedWordsCount == 6)
        #expect(readyReport.scheduledRecallReviewsCount >= 24)
        #expect(readyReport.isReadyForSwitchover == true)
        #expect(readyReport.averageFSRSIntervalDays > 0)
        #expect(readyReport.averagePredictedRetrievability > 0.0 && readyReport.averagePredictedRetrievability <= 1.0)
    }
}
