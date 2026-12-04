import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("Learning Engine V2 — Phase 1 Tests")
@MainActor
struct LearningEngineV2Phase1Tests {

    private func makeInMemoryContainer() throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: VocabularyWord.self,
            VocabularyTopic.self,
            ReviewRecord.self,
            configurations: config
        )
    }

    // MARK: - 1–3. New Word Promotion Rules (§4)

    @Test("T01-T03: Flashcard and Multiple Choice keep New Word; independent Active Recall promotes to Familiar")
    func test01_to_03_NewWordPromotionRules() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let word = VocabularyWord(
            word: "adapt",
            partOfSpeech: "verb",
            ipa: "/əˈdæpt/",
            vietnameseMeaning: "thích nghi"
        )
        context.insert(word)
        let day0 = Date(timeIntervalSince1970: 1_780_000_000)

        // 1. Xem flashcard (familiarization) -> giữ New Word
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .familiarization, result: .correctFirstTry, at: day0, sessionID: UUID())
        #expect(word.memoryLevel == .newWord)

        // 2. Trả lời đúng Multiple Choice -> giữ New Word
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recognitionMeaning, result: .correctFirstTry, at: day0, sessionID: UUID())
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .listeningRecognition, result: .correctFirstTry, at: day0, sessionID: UUID())
        #expect(word.memoryLevel == .newWord)

        // 3. Tự nhớ Active Recall đúng ngay lần đầu không gợi ý -> Familiar (lịch 1 ngày)
        let recallOutcome = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            at: day0,
            sessionID: UUID(),
            contextFingerprint: "ctx-adapt-1"
        )
        #expect(recallOutcome.newLevel == .familiar)
        #expect(word.memoryLevel == .familiar)
        #expect(word.intervalDays == 1)
    }

    // MARK: - 4–6. Scheduled Review vs Extra Practice & Solid -> Mastered (§4 & §5 & §6)

    @Test("T04-T06: Extra Practice never inflates interval; Solid -> Mastered decouples speaking and requires >= 2 distinct contexts")
    func test04_to_06_ScheduledVsExtraPracticeAndMasteredMultiContext() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let word = VocabularyWord(
            word: "resilient",
            partOfSpeech: "adjective",
            ipa: "/rɪˈzɪl.i.ənt/",
            vietnameseMeaning: "kiên cường",
            speakingPassed: false
        )
        context.insert(word)
        let day0 = Date(timeIntervalSince1970: 1_780_100_000)

        // Ngày 0: New -> Familiar (hẹn ôn sau 1 ngày)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .familiar)
        let firstScheduledAt = word.nextReviewAt

        // 4. Luyện thêm TRƯỚC hạn (sau 4 giờ) -> không tăng bậc, không đẩy lịch
        let extraAt = day0.addingTimeInterval(4 * 3600)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: extraAt, sessionID: UUID(), contextFingerprint: "ctx-extra")
        #expect(word.memoryLevel == .familiar)
        #expect(word.intervalDays == 1)
        #expect(word.nextReviewAt == firstScheduledAt)

        // 5. Ôn đúng hạn ngày 1 -> Familiar -> Solid (interval 3 ngày)
        let day1 = day0.addingTimeInterval(86400)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: day1, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .solid)
        #expect(word.intervalDays == 3)

        // Ngày 4: Ôn đúng hạn với CÙNG ngữ cảnh cũ ctx-1 -> vẫn Solid (tổng 2 lượt cách quãng sau Familiar)
        let day4 = day1.addingTimeInterval(86400 * 3)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: day4, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .solid)
        #expect(word.intervalDays == 7)

        // Ngày 11 nếu vẫn chỉ lặp ctx-1 -> KHÔNG lên Mastered vì thiếu >= 2 ngữ cảnh khác nhau
        let day11 = day4.addingTimeInterval(86400 * 7)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: day11, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .solid)

        // Lượt đến hạn kế tiếp với ngữ cảnh MỚI (ctx-2), không cần Speaking 80% -> lên Mastered!
        let day25 = day11.addingTimeInterval(86400 * 14)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallCloze, result: .correctFirstTry, at: day25, sessionID: UUID(), contextFingerprint: "ctx-2")
        #expect(word.memoryLevel == .mastered)
        #expect(word.isSpeakingPassed == false)
    }

    // MARK: - 7–10. Demotion Cap, Hint, Reveal (§5)

    @Test("T07-T10: Mastered lapse steps down 1 level max per session; Hint and Reveal flag extra review without promotion")
    func test07_to_10_DemotionCapHintAndRevealRules() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let day0 = Date(timeIntervalSince1970: 1_780_200_000)

        let masteredWord = VocabularyWord(
            word: "coherent",
            partOfSpeech: "adjective",
            ipa: "/kəʊˈhɪə.rənt/",
            vietnameseMeaning: "mạch lạc",
            learningStatusRaw: "mastered",
            repetitionLevel: 5,
            intervalDays: 14,
            memoryLevelRaw: WordMemoryLevel.mastered.rawValue,
            nextReviewAt: day0.addingTimeInterval(-3600)
        )
        context.insert(masteredWord)

        // 7 & 8. Sai nhiều lần liên tiếp trong cùng một sessionID chỉ hạ tối đa 1 bậc (Mastered -> Solid)
        let sameSession = UUID()
        _ = srs.applyLearningAttempt(to: masteredWord, exerciseKind: .recallTyping, result: .incorrect, at: day0, sessionID: sameSession, errorType: .forgotten)
        #expect(masteredWord.memoryLevel == .solid)
        #expect(masteredWord.intervalDays == 1)
        #expect((masteredWord.lapseCount ?? 0) == 1)

        _ = srs.applyLearningAttempt(to: masteredWord, exerciseKind: .recallTyping, result: .incorrect, at: day0.addingTimeInterval(30), sessionID: sameSession, errorType: .forgotten)
        #expect(masteredWord.memoryLevel == .solid)
        #expect((masteredWord.lapseCount ?? 0) == 1)

        // 9. correctWithHint: không nâng bậc, gắn needsExtraReview, rút ngắn interval tối thiểu 1 ngày
        let familiarWord = VocabularyWord(
            word: "fluent",
            partOfSpeech: "adjective",
            ipa: "/ˈfluː.ənt/",
            vietnameseMeaning: "trôi chảy",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            intervalDays: 7,
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            nextReviewAt: day0.addingTimeInterval(-60)
        )
        context.insert(familiarWord)
        _ = srs.applyLearningAttempt(to: familiarWord, exerciseKind: .recallTyping, result: .correctWithHint, hintLevel: 1, at: day0, sessionID: UUID())
        #expect(familiarWord.memoryLevel == .familiar)
        #expect(familiarWord.isFlaggedForExtraReview == true)
        #expect(familiarWord.intervalDays == 3)

        // 10. correctAfterReveal: không nâng bậc, gắn needsExtraReview, lịch ôn lại 1 ngày
        familiarWord.needsExtraReview = false
        familiarWord.nextReviewAt = day0.addingTimeInterval(86400 * 5)
        _ = srs.applyLearningAttempt(to: familiarWord, exerciseKind: .recallTyping, result: .correctAfterReveal, at: day0, sessionID: UUID())
        #expect(familiarWord.memoryLevel == .familiar)
        #expect(familiarWord.isFlaggedForExtraReview == true)
        #expect(familiarWord.intervalDays == 1)
        #expect(familiarWord.nextReviewAt <= day0.addingTimeInterval(86400 + 5))
    }

    // MARK: - 11–12. Minor Typo, UK/US & Audio Error Protection (§5 & §14)

    @Test("T11-T12: Minor 1-char typo and audio/speech errors never demote; UK/US spelling accepted as correctFirstTry")
    func test11_to_12_TypoUKUSAndAudioErrorProtection() throws {
        // 11. AnswerEvaluator kiểm tra lỗi đánh máy 1 ký tự & chính tả UK/US
        let typoOutcome = AnswerEvaluator.evaluateContextualRecallDetailed(
            userAnswer: "enviroment",
            expectedAnswer: "environment",
            targetWord: "environment"
        )
        #expect(typoOutcome.resultType == .incorrect)
        #expect(typoOutcome.errorType == .minorTypo)
        #expect(typoOutcome.isMinorTypo == true)

        let ukOutcome = AnswerEvaluator.evaluateContextualRecallDetailed(
            userAnswer: "colour",
            expectedAnswer: "color",
            targetWord: "color"
        )
        #expect(ukOutcome.resultType == .correctFirstTry)

        let ukOrganiseOutcome = AnswerEvaluator.evaluateContextualRecallDetailed(
            userAnswer: "organise",
            expectedAnswer: "organize",
            targetWord: "organize"
        )
        #expect(ukOrganiseOutcome.resultType == .correctFirstTry)

        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let word = VocabularyWord(
            word: "environment",
            partOfSpeech: "noun",
            ipa: "/ɪnˈvaɪ.rən.mənt/",
            vietnameseMeaning: "môi trường",
            learningStatusRaw: "mastered",
            repetitionLevel: 5,
            intervalDays: 14,
            memoryLevelRaw: WordMemoryLevel.mastered.rawValue
        )
        context.insert(word)

        // Lỗi đánh máy nhỏ -> không bị tụt bậc Mastered -> Solid
        _ = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: typoOutcome.resultType,
            userResponse: "enviroment",
            at: Date(),
            sessionID: UUID(),
            errorType: typoOutcome.errorType
        )
        #expect(word.memoryLevel == .mastered)
        #expect((word.lapseCount ?? 0) == 0)

        // 12. Lỗi audio / speech -> không bao giờ hạ bậc trí nhớ
        _ = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .speaking,
            result: .incorrect,
            userResponse: "",
            at: Date(),
            sessionID: UUID(),
            errorType: .audioOrSpeechIssue
        )
        #expect(word.memoryLevel == .mastered)
    }

    // MARK: - 13–16. Dynamic Context Rotation, Retry Switch & Polysemy (§7)

    @Test("T13-T16: Flashcard != Active Recall; failed cloze retries with new context or recallTyping; homographs isolated")
    func test13_to_16_DynamicContextRotationAndRetryFallback() {
        let apple = VocabularyWord(
            word: "Apple",
            partOfSpeech: "noun",
            ipa: "/ˈæp.əl/",
            vietnameseMeaning: "Quả táo",
            exampleSentence: "An apple a day keeps the doctor away.",
            exampleTranslation: "Mỗi ngày một quả táo giúp tránh xa bác sĩ."
        )
        let poolWord1 = VocabularyWord(word: "Water", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "Nước", exampleSentence: "Drinking enough water is essential for your health.", exampleTranslation: "Uống đủ nước rất thiết yếu.")
        let poolWord2 = VocabularyWord(word: "House", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "Ngôi nhà", exampleSentence: "They live in a beautiful house near the park.", exampleTranslation: "Họ sống trong một ngôi nhà đẹp.")

        // 13. Flashcard làm quen != Active Recall trong cùng combined session
        let planned = SessionPlanner.buildCombinedSessionQueue(
            newWords: [apple],
            dueReviewWords: [],
            allPoolWords: [apple, poolWord1, poolWord2],
            hasAudio: false,
            includeSpeaking: false,
            seed: 42
        )
        let introFP = planned.queue.first(where: { $0.mode == .familiarization })?.contextFingerprint
        let recallItem = planned.queue.first(where: { $0.mode.isRecall && $0.wordID == apple.id })
        #expect(introFP != nil)
        #expect(recallItem != nil)
        if let recallFP = recallItem?.contextFingerprint {
            #expect(recallFP != introFP)
        }

        // 14. Sai câu Cloze khi còn câu mới khác -> retry dùng câu MỚI
        let singleSentenceWord = VocabularyWord(
            word: "resilience",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "khả năng phục hồi",
            exampleSentence: "Her quiet resilience inspired the whole team.",
            exampleTranslation: "Khả năng phục hồi bền bỉ của cô ấy truyền cảm hứng cho cả đội.",
            additionalExamplesRaw: "Economic resilience matters during a downturn. :: Khả năng phục hồi kinh tế rất quan trọng khi suy thoái."
        )
        let history = SessionContextHistory()
        let firstCloze = QuizEngine.makeRecallItem(for: singleSentenceWord, quickCheck: false, contextHistory: history, purpose: .activeRecall)
        #expect(firstCloze.mode == .recallCloze)

        var retryQueue = [firstCloze]
        let insertedNewCtx = QuizEngine.reinsertContextualRetryItem(
            firstCloze,
            into: &retryQueue,
            currentIndex: 0,
            poolMeanings: ["khả năng phục hồi", "kiên nhẫn"],
            poolEnglishTerms: ["resilience", "patience"],
            maxAttempts: 2,
            contextHistory: history,
            targetWordObject: singleSentenceWord
        )
        #expect(insertedNewCtx != nil)
        #expect(retryQueue.count == 2)
        if let secondFP = retryQueue[1].contextFingerprint, let firstFP = firstCloze.contextFingerprint {
            #expect(secondFP != firstFP)
        }

        // 15. Khi hết câu cloze hợp lệ để retry -> tự chuyển sang recallTyping (không lặp lại câu cloze cũ)
        let strictSingleWord = VocabularyWord(
            word: "ephemeral",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "phù du",
            exampleSentence: "The ephemeral beauty of cherry blossoms draws huge crowds.",
            exampleTranslation: "Vẻ đẹp phù du của hoa anh đào thu hút đông đảo du khách."
        )
        let exhaustHistory = SessionContextHistory()
        let clozeItem = QuizEngine.makeRecallItem(for: strictSingleWord, quickCheck: false, contextHistory: exhaustHistory, purpose: .activeRecall)
        #expect(clozeItem.mode == .recallCloze)
        var exhaustedQueue = [clozeItem]
        let fallbackRetryIdx = QuizEngine.reinsertContextualRetryItem(
            clozeItem,
            into: &exhaustedQueue,
            currentIndex: 0,
            poolMeanings: ["phù du", "vĩnh cửu"],
            poolEnglishTerms: ["ephemeral", "eternal"],
            maxAttempts: 2,
            contextHistory: exhaustHistory,
            targetWordObject: strictSingleWord
        )
        #expect(fallbackRetryIdx == 1)
        #expect(exhaustedQueue[1].mode == .recallTyping)
        #expect(exhaustedQueue[1].clozeSentence == nil)

        // 16. Từ đồng hình khác nghĩa / khác từ loại: book (verb) vs book (noun), bank (sông) vs bank (tiền)
        let bookVerb = VocabularyWord(word: "book", partOfSpeech: "verb", ipa: "/bʊk/", vietnameseMeaning: "đặt chỗ trước", exampleSentence: "Please book a table for six.", exampleTranslation: "Vui lòng đặt bàn cho sáu người.")
        let bookNoun = VocabularyWord(word: "book", partOfSpeech: "noun", ipa: "/bʊk/", vietnameseMeaning: "quyển sách", exampleSentence: "She borrowed a reference book.", exampleTranslation: "Cô ấy mượn một quyển sách tham khảo.")
        let bankRiver = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "/bæŋk/", vietnameseMeaning: "bờ sông", exampleSentence: "We walked along the river bank.", exampleTranslation: "Chúng tôi đi dạo dọc bờ sông.")
        let bankMoney = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "/bæŋk/", vietnameseMeaning: "ngân hàng", exampleSentence: "The bank approved my small loan.", exampleTranslation: "Ngân hàng đã duyệt khoản vay nhỏ của tôi.")

        let bvSentences = Set(ContextSelector.exampleBank(for: bookVerb).map(\.sentence))
        let bnSentences = Set(ContextSelector.exampleBank(for: bookNoun).map(\.sentence))
        let brSentences = Set(ContextSelector.exampleBank(for: bankRiver).map(\.sentence))
        let bmSentences = Set(ContextSelector.exampleBank(for: bankMoney).map(\.sentence))
        #expect(bvSentences.intersection(bnSentences).isEmpty)
        #expect(brSentences.intersection(bmSentences).isEmpty)
    }

    // MARK: - 17. Data Audit: Seeder & CSV Integrity (§7)

    @Test("T17: Seeder senses have no duplicate primary examples and single-cloze rejects multi-target sentences")
    func test17_DataAuditAndSingleClozeSafety() throws {
        // Kiểm tra ContextSelector chặn câu xuất hiện từ mục tiêu >= 2 lần
        #expect(ContextSelector.generateSingleClozeSentence(
            sentence: "Equal treatment is not equal pay.",
            surfaceForm: "equal"
        ) == nil)
        #expect(ContextSelector.generateSingleClozeSentence(
            sentence: "They signed a three-year contract last month.",
            surfaceForm: "contract"
        ) == "They signed a three-year [ ______ ] last month.")

        // Kiểm tra SampleVocabularySeeder: các từ đã tinh chỉnh đa nghĩa/mẫu không trùng câu ví dụ gốc,
        // và khi seed đủ 20 từ + CuratedExampleBank thì audit ghi nhận 0 câu trùng chính xác trong mỗi từ.
        for dedupedTerm in ["Furniture", "Book", "Design", "Car", "House", "Water", "Apple"] {
            if let sample = SampleVocabularySeeder.sampleWords.first(where: { $0.word.caseInsensitiveCompare(dedupedTerm) == .orderedSame }) {
                let sampleFP = ContextSelector.contextFingerprint(for: sample.exampleSentence)
                for sense in SampleVocabularySeeder.builtInSenses(for: sample.word) {
                    #expect(ContextSelector.contextFingerprint(for: sense.exampleSentence) != sampleFP)
                }
            }
        }

        let seedContainer = try makeInMemoryContainer()
        let seedContext = seedContainer.mainContext
        _ = SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: seedContext, preserveSampleProgress: false)
        let seededWords = try seedContext.fetch(FetchDescriptor<VocabularyWord>())
        let auditSummary = VocabularyDataAuditor.auditWords(seededWords)
        #expect(auditSummary.totalWordsAudited == 20)
        #expect(auditSummary.exactDuplicateSentencesCount == 0)

        // Nếu truy cập được thư mục Data CSV từ test runner, kiểm tra toàn bộ 5,000 rows không còn câu < 5 từ
        let dataDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Data")
        if FileManager.default.fileExists(atPath: dataDir.path) {
            let discovery = ForumFlashImporter.discoverSpecs(in: dataDir)
            let prepared = ForumFlashImporter.prepareParsedFiles(discovery: discovery, customDirectory: dataDir)
            #expect(prepared.missingFiles.isEmpty)
            let allRows = prepared.parsedFiles.flatMap(\.rows)
            #expect(allRows.count == 5000)
            var shortCount = 0
            for row in allRows {
                for sentence in row.examples {
                    let wordCount = sentence.split(whereSeparator: { $0.isWhitespace }).count
                    if wordCount < 5 {
                        shortCount += 1
                    }
                }
            }
            #expect(shortCount == 0)
        }
    }

    // MARK: - 18–21. Screen Time Quiz & Combined Session Rules (§10 & §11)

    @Test("T18-T21: Screen Time Quiz filters New Words, shrinks safely, updates shared SRS; Combined Session takes 3 new + only due old")
    func test18_to_21_SmartScreenTimeQuizAndCombinedSelection() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let day0 = Date(timeIntervalSince1970: 1_780_300_000)

        let newA = VocabularyWord(word: "novelty", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "sự mới mẻ", cefrLevel: "A1")
        let newB = VocabularyWord(word: "breeze", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "làn gió nhẹ", cefrLevel: "A1")
        let newC = VocabularyWord(word: "anchor", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "mỏ neo", cefrLevel: "A1")
        let newD = VocabularyWord(word: "lantern", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "đèn lồng", cefrLevel: "A1")
        let learnedDue = VocabularyWord(word: "strategy", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "chiến lược", exampleSentence: "The new strategy increased exports.", exampleTranslation: "Chiến lược mới giúp tăng xuất khẩu.", cefrLevel: "B1")
        let learnedFuture = VocabularyWord(word: "harbour", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "bến cảng", exampleSentence: "Boats rested safely in the harbour.", exampleTranslation: "Thuyền neo đậu an toàn trong bến cảng.", cefrLevel: "B1")
        let learnedSolid = VocabularyWord(word: "mentor", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "người cố vấn", exampleSentence: "A good mentor shares honest feedback.", exampleTranslation: "Một cố vấn tốt chia sẻ phản hồi chân thành.", cefrLevel: "B1")

        let col = VocabularyTopic(name: "Core", isDefault: true, isEnabled: true, isInMyLibrary: true, words: [newA, newB, newC, newD, learnedDue, learnedFuture, learnedSolid])
        for w in [newA, newB, newC, newD, learnedDue, learnedFuture, learnedSolid] {
            w.topics = [col]
            context.insert(w)
        }
        context.insert(col)

        // Kích hoạt 3 từ đã học: chỉ learnedDue là đến hạn, learnedFuture & learnedSolid còn xa
        _ = srs.applyLearningAttempt(to: learnedDue, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: UUID())
        learnedDue.nextReviewAt = day0.addingTimeInterval(-3600)
        _ = srs.applyLearningAttempt(to: learnedFuture, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: UUID())
        learnedFuture.nextReviewAt = day0.addingTimeInterval(86400 * 3)
        _ = srs.applyLearningAttempt(to: learnedSolid, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: UUID())
        learnedSolid.nextReviewAt = day0.addingTimeInterval(86400 * 5)
        try context.save()

        // 18. Smart Screen Time Quiz loại tuyệt đối New Word và dùng cấu trúc 3 chặng
        let mixedInput = [newA, learnedDue, learnedFuture, learnedSolid]
        let shieldQueue = SessionPlanner.buildSmartScreenTimeQuizQueue(
            for: mixedInput,
            allPoolWords: mixedInput + [newB, newC],
            preferSilentShortMode: true,
            seed: 7
        )
        #expect(shieldQueue.count == 3)
        #expect(!shieldQueue.contains(where: { $0.wordID == newA.id }))
        #expect(shieldQueue[0].mode.exerciseKind.isRecognitionExercise)
        #expect(shieldQueue[1].mode.isRecall)
        #expect(shieldQueue[2].mode.isRecall)

        // 19. Thiếu từ đã học: 1–2 từ co giãn an toàn, toàn New Word trả mảng rỗng
        #expect(SessionPlanner.buildSmartScreenTimeQuizQueue(for: [newA, newB], allPoolWords: mixedInput).isEmpty)
        let shortQueue = SessionPlanner.buildSmartScreenTimeQuizQueue(for: [learnedDue, learnedFuture], allPoolWords: mixedInput)
        #expect(shortQueue.count == 2)

        // 21. Combined Session V2: mặc định 3 từ mới (khi chưa ghi UserDefaults) + CHỈ lấy từ đã đến hạn
        let freshDefaultsName = "LearningEngineV2.test21.\(UUID().uuidString)"
        let cleanDefaults = try #require(UserDefaults(suiteName: freshDefaultsName))
        defer { cleanDefaults.removePersistentDomain(forName: freshDefaultsName) }
        #expect(SessionPlanner.configuredCombinedNewWordsCount(defaults: cleanDefaults) == 3)

        let combinedPick = QuizEngine.fetchWordsForCombinedSession(
            context: context,
            maxNewCount: SessionPlanner.configuredCombinedNewWordsCount(defaults: cleanDefaults),
            maxDueReviewCount: SessionPlanner.defaultCombinedDueReviewCount,
            includeSupplementaryLearnedIfNeeded: false,
            now: day0
        )
        #expect(combinedPick.newWords.count == 3)
        #expect(combinedPick.dueReviewWords.map(\.id) == [learnedDue.id])
        #expect(!combinedPick.dueReviewWords.contains(where: { $0.id == learnedFuture.id || $0.id == learnedSolid.id }))

        // 20. Shield Quiz sai cập nhật thẳng lên VocabularyWord & ReviewRecord chung
        _ = srs.applyLearningAttempt(
            to: learnedDue,
            exerciseKind: shieldQueue[1].mode.exerciseKind,
            result: .incorrect,
            sessionType: "shieldUnlock",
            at: day0,
            sessionID: UUID()
        )
        #expect(learnedDue.isFlaggedForExtraReview == true)
        #expect(learnedDue.incorrectCount >= 1)
    }

    // MARK: - 22–23. Idempotency, Cloud Sync Merge & Legacy Migration (§5 & §15)

    @Test("T22-T23: eventKey prevents duplicate SRS updates; Cloud merge deduplicates eventKey and unions contexts; legacy rows migrate cleanly")
    func test22_to_23_IdempotencySyncMergeAndLegacyMigration() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let srs = SRSEngine()
        let now = Date(timeIntervalSince1970: 1_780_400_000)

        let word = VocabularyWord(word: "catalyst", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "chất xúc tác")
        context.insert(word)

        // 22a. Cùng eventKey gọi 2 lần -> chỉ ghi 1 ReviewRecord và 1 lần nâng interval
        let sess = UUID()
        let eventKey = "\(sess.uuidString):q1:1"
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: now, sessionID: sess, eventKey: eventKey, contextFingerprint: "fp-a")
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: now, sessionID: sess, eventKey: eventKey, contextFingerprint: "fp-a")
        #expect(word.reviewRecords.count == 1)
        #expect(word.correctCount == 1)
        #expect(word.memoryLevel == .familiar)

        // 22b. Cloud Sync merge loại trùng ReviewRecordSnapshot theo eventKey & union distinctRecallContextHashesRaw
        let wID = word.id
        let localSnap = WordProgressRecordSnapshot(
            wordID: wID,
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            intervalDays: 7,
            correctCount: 3,
            incorrectCount: 0,
            hintUsageCount: 0,
            learnedAt: now,
            lastReviewedAt: now,
            nextReviewAt: now.addingTimeInterval(86400 * 7),
            distinctRecallContextHashesRaw: "fp-a"
        )
        let remoteSnap = WordProgressRecordSnapshot(
            wordID: wID,
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            intervalDays: 7,
            correctCount: 3,
            incorrectCount: 0,
            hintUsageCount: 0,
            learnedAt: now,
            lastReviewedAt: now,
            nextReviewAt: now.addingTimeInterval(86400 * 7),
            distinctRecallContextHashesRaw: "fp-b"
        )
        let revLocal = ReviewRecordSnapshot(
            id: UUID(),
            wordID: wID,
            reviewedAt: now,
            resultTypeRaw: "correctFirstTry",
            hintLevelUsed: 0,
            timeTakenSeconds: 4,
            userResponse: "catalyst",
            stageRaw: "writing",
            attemptNumber: 1,
            sessionTypeRaw: "reviewSession",
            eventKey: eventKey
        )
        let revRemoteDup = ReviewRecordSnapshot(
            id: UUID(),
            wordID: wID,
            reviewedAt: now,
            resultTypeRaw: "correctFirstTry",
            hintLevelUsed: 0,
            timeTakenSeconds: 4,
            userResponse: "catalyst",
            stageRaw: "writing",
            attemptNumber: 1,
            sessionTypeRaw: "reviewSession",
            eventKey: eventKey
        )
        let localPayload = ScrollingoCloudSyncPayload(
            ownerId: "user-1",
            displayName: "User",
            updatedAt: now,
            workspace: AccountWorkspaceSnapshot(
                wordProgress: [localSnap],
                builtInCollections: [],
                customCollections: [],
                customWords: [],
                reviewRecords: [revLocal],
                activeSessionData: nil,
                preferences: .cleanDefaults
            )
        )
        let remotePayload = ScrollingoCloudSyncPayload(
            ownerId: "user-1",
            displayName: "User",
            updatedAt: now.addingTimeInterval(10),
            workspace: AccountWorkspaceSnapshot(
                wordProgress: [remoteSnap],
                builtInCollections: [],
                customCollections: [],
                customWords: [],
                reviewRecords: [revRemoteDup],
                activeSessionData: nil,
                preferences: .cleanDefaults
            )
        )
        let merged = ScrollingoCloudSyncService.mergePayloads(local: localPayload, remote: remotePayload)
        #expect(merged.workspace.reviewRecords.count == 1)
        let mergedHashes = Set((merged.workspace.wordProgress.first?.distinctRecallContextHashesRaw ?? "").split(separator: "|").map(String.init))
        #expect(mergedHashes == ["fp-a", "fp-b"])

        // 23. Dữ liệu cũ trước V2 (các trường V53 = nil) giữ nguyên bậc và cập nhật mượt ở lượt ôn kế tiếp
        let legacyWord = VocabularyWord(
            word: "harbor",
            partOfSpeech: "noun",
            ipa: "/ˈhɑːr.bər/",
            vietnameseMeaning: "bến cảng",
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            intervalDays: 3,
            multipleChoicePassed: true,
            writingPassed: true,
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            spacedRecallSuccessCount: 2,
            nextReviewAt: now.addingTimeInterval(-3600)
        )
        #expect(legacyWord.distinctRecallContextHashesRaw == nil)
        #expect(legacyWord.lastDemotedSessionID == nil)
        #expect(legacyWord.memoryLevel == .solid)

        legacyWord.recordDistinctRecallContext("legacy-baseline")
        _ = srs.applyLearningAttempt(
            to: legacyWord,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            at: now,
            sessionID: UUID(),
            contextFingerprint: "fp-new-ctx"
        )
        #expect(legacyWord.memoryLevel == .mastered)
        #expect(legacyWord.distinctRecallContextHashes.count == 2)
    }
}
