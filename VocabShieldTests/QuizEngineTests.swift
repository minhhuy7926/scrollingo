import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("Quiz Engine, Evaluation & Progressive Hints Tests")
struct QuizEngineTests {

    @Test("Text normalization strips whitespaces, punctuation and applies lowercase")
    func testNormalization() {
        #expect(QuizEngine.normalize("  Apple  ") == "apple")
        #expect(QuizEngine.normalize("Architecture.") == "architecture")
        #expect(QuizEngine.normalize("Café") == "cafe")
        #expect(QuizEngine.normalize("HELLO WORLD") == "hello world")
    }

    @Test("evaluate matches exact words and flags hint levels accurately")
    func testEvaluateAnswers() {
        // Exact match without hints -> correctFirstTry
        let res1 = QuizEngine.evaluate(userAnswer: "Apple", targetWord: "apple", hintLevel: .none)
        #expect(res1 == .correctFirstTry)

        // Exact match with hint -> correctWithHint
        let res2 = QuizEngine.evaluate(userAnswer: "apple", targetWord: "apple", hintLevel: .masked)
        #expect(res2 == .correctWithHint)

        // Exact match with reveal -> revealed
        let res3 = QuizEngine.evaluate(userAnswer: "apple", targetWord: "apple", hintLevel: .reveal)
        #expect(res3 == .revealed)

        // Wrong answer -> incorrect
        let res4 = QuizEngine.evaluate(userAnswer: "banana", targetWord: "apple", hintLevel: .none)
        #expect(res4 == .incorrect)

        // Empty answer -> incorrect
        let res5 = QuizEngine.evaluate(userAnswer: "", targetWord: "apple", hintLevel: .none)
        #expect(res5 == .incorrect)
    }

    @Test("Mandatory Acceptance Criteria: House vs Water and Word Evaluation Suite")
    func testWordEvaluationRegression() {
        // 1. House + house -> Correct
        #expect(QuizEngine.evaluate(userAnswer: "house", targetWord: "House", hintLevel: .none) == .correctFirstTry)

        // 2. House + HOUSE -> Correct
        #expect(QuizEngine.evaluate(userAnswer: "HOUSE", targetWord: "House", hintLevel: .none) == .correctFirstTry)

        // 3. House + water -> INCORRECT (CRITICAL REGRESSION FIX: Never evaluate as correct)
        #expect(QuizEngine.evaluate(userAnswer: "water", targetWord: "House", hintLevel: .none) == .incorrect)

        // 4. Computer + computer -> Correct
        #expect(QuizEngine.evaluate(userAnswer: "computer", targetWord: "Computer", hintLevel: .none) == .correctFirstTry)

        // 5. Computer + tech -> Incorrect
        #expect(QuizEngine.evaluate(userAnswer: "tech", targetWord: "Computer", hintLevel: .none) == .incorrect)

        // 6. Car + car -> Correct
        #expect(QuizEngine.evaluate(userAnswer: "car", targetWord: "Car", hintLevel: .none) == .correctFirstTry)

        // 7. Car + house -> Incorrect
        #expect(QuizEngine.evaluate(userAnswer: "house", targetWord: "Car", hintLevel: .none) == .incorrect)

        // 8. Compound word variants (hairdryer / hair dryer / hair-dryer)
        #expect(QuizEngine.evaluate(userAnswer: "hair dryer", targetWord: "hairdryer", hintLevel: .none) == .correctFirstTry)
        #expect(QuizEngine.evaluate(userAnswer: "hair-dryer", targetWord: "hairdryer", hintLevel: .none) == .correctFirstTry)
    }

    @Test("Masked hint formats characters with start and end revealed")
    func testMaskedHintGeneration() {
        #expect(QuizEngine.generateMaskedHint(for: "apple") == "a _ _ _ e")
        #expect(QuizEngine.generateMaskedHint(for: "cat") == "c _ t")
        #expect(QuizEngine.generateMaskedHint(for: "go") == "g _")
        #expect(QuizEngine.generateMaskedHint(for: "a") == "a")
    }

    @Test("Cloze sentence generation hides target word case-insensitively")
    func testClozeSentence() {
        let sentence = "An apple a day keeps the doctor away."
        let cloze = QuizEngine.generateClozeSentence(sentence: sentence, targetWord: "apple")
        #expect(cloze.contains("[ ______ ]"))
        #expect(!cloze.contains("apple"))
    }

    @Test("QuizSessionState machine enforces answering -> checking -> correct/incorrect -> completed transitions")
    func testQuizSessionStateMachineAndQuestionIdentity() {
        let w1 = VocabularyWord(word: "house", partOfSpeech: "noun", ipa: "/haʊs/", vietnameseMeaning: "Ngôi nhà")
        let w2 = VocabularyWord(word: "water", partOfSpeech: "noun", ipa: "/ˈwɔːtər/", vietnameseMeaning: "Nước")
        let q1 = QuizQuestion(from: w1)
        let q2 = QuizQuestion(from: w2)

        // Stable identity matches VocabularyWord.id
        #expect(q1.id == w1.id)
        #expect(q2.id == w2.id)
        #expect(q1.id != q2.id)

        var state: QuizSessionState = .answering
        #expect(state.canSubmitAnswer)
        #expect(!state.isShowingFeedback)

        // Transition to checking locks further submissions (TC06)
        state = .checking
        #expect(!state.canSubmitAnswer)

        // Evaluate "house" for "Ngôi nhà" -> Correct (TC03)
        let evalCorrect = QuizEngine.evaluate(userAnswer: "house", targetWord: q1.targetWord, hintLevel: .none)
        #expect(evalCorrect == .correctFirstTry)
        state = evalCorrect.isSuccess ? .correct : .incorrect
        #expect(state == .correct)
        #expect(state.isShowingFeedback)
        #expect(!state.canSubmitAnswer)

        // Advance to next question resets to answering (TC09)
        state = .answering
        #expect(state.canSubmitAnswer)

        // Evaluate "water" for "Ngôi nhà" -> Incorrect (TC04)
        let evalIncorrect = QuizEngine.evaluate(userAnswer: "water", targetWord: q1.targetWord, hintLevel: .none)
        #expect(evalIncorrect == .incorrect)
        state = evalIncorrect.isSuccess ? .correct : .incorrect
        #expect(state == .incorrect)
        #expect(state.isShowingFeedback)

        // Complete after final question (TC12)
        state = .completed
        #expect(!state.canSubmitAnswer)
        #expect(!state.isShowingFeedback)
    }

    @Test("Immediate feedback sentence & paired Vietnamese translation for bill and share")
    func testPairedTranslationAndCompletedClozeFeedback() {
        let bill = VocabularyWord(
            word: "bill",
            partOfSpeech: "Danh từ",
            ipa: "/bɪl/",
            vietnameseMeaning: "dự luật",
            exampleSentence: "The bill was blocked in the upper house.",
            exampleTranslation: "",
            additionalExamplesRaw: "A private member's bill rarely becomes law."
        )

        // Swiping examples in Familiarization carousel resolves exact paired Vietnamese translations
        let cards = bill.displayExampleItems()
        #expect(cards.count == 2)
        #expect(cards[0].sentence == "The bill was blocked in the upper house.")
        #expect(cards[0].translation == "Dự luật đã bị chặn lại tại thượng viện.")
        #expect(cards[1].sentence == "A private member's bill rarely becomes law.")
        #expect(cards[1].translation == "Một dự luật do một nghị sĩ đệ trình hiếm khi được thông qua thành luật.")

        // Cloze recall picks second example ("A private member's bill rarely becomes law."),
        // provides completed sentence + matching translation + distinct extra example + its own translation.
        let recallItem = QuizEngine.makeRecallItem(for: bill, quickCheck: false)
        #expect(recallItem.mode == .recallCloze)
        #expect(recallItem.completedSentence == "A private member's bill rarely becomes law.")
        #expect(recallItem.completedSentenceTranslation == "Một dự luật do một nghị sĩ đệ trình hiếm khi được thông qua thành luật.")
        #expect(recallItem.highlightedAnswerInSentence == "bill")
        #expect(recallItem.extraExampleSentence == "The bill was blocked in the upper house.")
        #expect(recallItem.extraExampleTranslation == "Dự luật đã bị chặn lại tại thượng viện.")
    }

    @Test("Sense-matched word illustrations avoid collection topic icon fallback and hide when missing")
    @MainActor
    func testSenseMatchedIllustrationsAndNoTopicChipFallback() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let techTopic = VocabularyTopic(
            name: "Technology & Digital Life",
            iconName: "cpu.fill",
            colorHex: "#6366F1",
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.builtIn.rawValue
        )
        context.insert(techTopic)

        let shareVerb = VocabularyWord(
            word: "share",
            partOfSpeech: "Động từ",
            ipa: "/ʃer/",
            vietnameseMeaning: "chia sẻ",
            exampleSentence: "The app shares location data with advertisers.",
            topics: [techTopic]
        )
        let billLaw = VocabularyWord(
            word: "bill",
            partOfSpeech: "Danh từ",
            ipa: "/bɪl/",
            vietnameseMeaning: "dự luật"
        )
        let billInvoice = VocabularyWord(
            word: "bill",
            partOfSpeech: "Danh từ",
            ipa: "/bɪl/",
            vietnameseMeaning: "hóa đơn tiền điện"
        )
        let abstractWord = VocabularyWord(
            word: "inevitability",
            partOfSpeech: "Danh từ",
            ipa: "",
            vietnameseMeaning: "tính tất yếu",
            topics: [techTopic]
        )
        let corruptCustom = VocabularyWord(
            word: "customMissing",
            partOfSpeech: "Danh từ",
            ipa: "",
            vietnameseMeaning: "từ không ảnh",
            customIllustrationFilename: "does_not_exist_corrupt.jpg",
            topics: [techTopic]
        )
        for w in [shareVerb, billLaw, billInvoice, abstractWord, corruptCustom] {
            context.insert(w)
        }
        try context.save()

        let service = VocabularyIllustrationService.shared
        let shareDesc = service.descriptor(for: shareVerb)
        #expect(shareDesc.isIllustratable == true)
        #expect(shareDesc.primarySymbol != "cpu.fill")
        #expect(shareDesc.primarySymbol == "square.and.arrow.up.fill")
        #expect(service.hasDisplayableIllustration(for: shareVerb) == true)

        let billLawDesc = service.descriptor(for: billLaw)
        let billInvoiceDesc = service.descriptor(for: billInvoice)
        #expect(billLawDesc.isIllustratable == true)
        #expect(billInvoiceDesc.isIllustratable == true)
        #expect(billLawDesc.primarySymbol != billInvoiceDesc.primarySymbol)

        #expect(service.descriptor(for: abstractWord).isIllustratable == false)
        #expect(service.hasDisplayableIllustration(for: abstractWord) == false)
        #expect(service.hasDisplayableIllustration(for: corruptCustom) == false)
    }

    @Test("Combined session selects 3 new + up to 2 due words per level/A1-C2, deduplicates, and interleaves tracks")
    @MainActor
    func testCombinedSessionSelectionAndInterleaving() throws {
        let now = Date()
        let colA = VocabularyTopic(name: "Government", isEnabled: true, isInMyLibrary: true, sortOrder: 0)
        let colB = VocabularyTopic(name: "Technology", isEnabled: true, isInMyLibrary: true, sortOrder: 1)
        let disabledCol = VocabularyTopic(name: "Disabled", isEnabled: false, isInMyLibrary: true, sortOrder: 2)

        // 12 A1 new words (one shared across colA & colB) + 1 B1 new word + 1 disabled A1 word
        var newA1: [VocabularyWord] = []
        for idx in 1...12 {
            let topics = idx == 1 ? [colA, colB] : [idx.isMultiple(of: 2) ? colB : colA]
            let w = VocabularyWord(
                word: "word\(idx)",
                partOfSpeech: "noun",
                ipa: "",
                vietnameseMeaning: "nghĩa \(idx)",
                cefrLevel: "A1",
                topics: topics
            )
            newA1.append(w)
        }
        let b1New = VocabularyWord(word: "algorithm", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "thuật toán", cefrLevel: "B1", topics: [colB])
        let disabledNew = VocabularyWord(word: "hidden", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "ẩn", cefrLevel: "A1", topics: [disabledCol])

        // 3 due A1 old words (one older overdue, one newer overdue with mistakes) + 1 future not-due A1 old word
        let dueOldest = VocabularyWord(
            word: "grade",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "điểm số",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            cefrLevel: "A1",
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            nextReviewAt: now.addingTimeInterval(-7200),
            topics: [colA]
        )
        let dueSecond = VocabularyWord(
            word: "share",
            partOfSpeech: "verb",
            ipa: "",
            vietnameseMeaning: "chia sẻ",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            incorrectCount: 3,
            cefrLevel: "A1",
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            nextReviewAt: now.addingTimeInterval(-3600),
            topics: [colB]
        )
        let dueThird = VocabularyWord(
            word: "bill",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "dự luật",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            cefrLevel: "A1",
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            nextReviewAt: now.addingTimeInterval(-600),
            topics: [colA]
        )
        let notDueFuture = VocabularyWord(
            word: "park",
            partOfSpeech: "verb",
            ipa: "",
            vietnameseMeaning: "đỗ xe",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            cefrLevel: "A1",
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            nextReviewAt: now.addingTimeInterval(86_400),
            topics: [colA]
        )

        colA.words = newA1.filter { $0.topics.contains(where: { $0.id == colA.id }) } + [dueOldest, dueThird, notDueFuture]
        colB.words = newA1.filter { $0.topics.contains(where: { $0.id == colB.id }) } + [b1New, dueSecond]
        disabledCol.words = [disabledNew]

        let selection = QuizEngine.selectWordsForCombinedSession(
            from: [colA, colB, disabledCol],
            preferredCEFRLevel: .a1,
            maxNewCount: 3,
            maxDueReviewCount: 2,
            now: now
        )
        #expect(selection.newWords.count == 3)
        #expect(selection.dueReviewWords.count == 2)
        #expect(selection.dueReviewWords.map(\.id) == [dueOldest.id, dueSecond.id])
        #expect(!selection.combinedWords.contains(where: { $0.id == disabledNew.id || $0.id == b1New.id || $0.id == notDueFuture.id }))
        #expect(Set(selection.combinedWords.map(\.id)).count == selection.combinedWords.count)

        let queue = QuizEngine.buildCombinedInterleavedQueue(
            newWords: selection.newWords,
            dueReviewWords: selection.dueReviewWords,
            allPoolWords: selection.combinedWords,
            hasAudio: true,
            seed: 51
        )
        #expect(!queue.isEmpty)
        #expect(queue.contains(where: { $0.mode == .familiarization }))
        #expect(queue.filter { $0.isDueReviewItem }.count == 2)

        // Familiarization -> Recognition -> Recall ordering is preserved for each new word, and first due item appears interleaved before all new words finish
        let firstDueIndex = try #require(queue.firstIndex(where: { $0.isDueReviewItem }))
        let lastIntroIndex = try #require(queue.lastIndex(where: { $0.mode == .familiarization }))
        #expect(firstDueIndex < lastIntroIndex)

        for newWord in selection.newWords {
            let introIdx = try #require(queue.firstIndex(where: { $0.wordID == newWord.id && $0.mode == .familiarization }))
            let recIdx = try #require(queue.firstIndex(where: { $0.wordID == newWord.id && $0.mode.exerciseKind.isRecognitionExercise }))
            let recallIdx = try #require(queue.firstIndex(where: { $0.wordID == newWord.id && $0.mode.exerciseKind.isRecallExercise }))
            #expect(introIdx < recIdx && recIdx < recallIdx)
        }

        // Shield quiz only selects Familiar/Solid/Mastered (never New Word)
        let shieldPick = QuizEngine.selectWordsForShieldUnlock(from: colA.words + colB.words + disabledCol.words, count: 5, now: now)
        #expect(shieldPick.allSatisfy { $0.memoryLevel != .newWord })
        #expect(!shieldPick.contains(where: { $0.id == disabledNew.id }))
    }

    @Test("All 5,000+ ForumFlash words partition completely across A1-C2 in every collection and bulk library load works")
    @MainActor
    func testFull5000WordsBalancedCEFRPartitioningAcrossAll25Collections() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let suiteName = "com.vocabshield.tests.v52.cefr5000.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.insertedWordsCount == 5_000)

        let addedCount = CollectionManagementService.addAllUnaddedBuiltInCollectionsToLibrary(context: context)
        #expect(addedCount >= 25)

        let ffTopics = try context.fetch(FetchDescriptor<VocabularyTopic>()).filter { $0.isForumFlashCollection }
        #expect(ffTopics.count == 25)

        // Every single one of the 25 collections has all 6 CEFR levels (A1..C2) non-empty and sums to 200
        for topic in ffTopics {
            #expect(topic.hasCurrentCEFRSummaryCache == true)
            let totals = topic.cachedCEFRTotals
            let topicSum = CEFRLevel.allCases.reduce(0) { $0 + (totals[$1] ?? 0) }
            #expect(topicSum == 200)
            for level in CEFRLevel.allCases {
                #expect((totals[level] ?? 0) > 0, "Collection \(topic.name) should have words in \(level.code)")
            }
            let builtUnits = CollectionLevelPartitioner.buildLevels(from: topic.words)
            #expect(builtUnits.count == topic.fastStudyLevelsCount)
        }

        let snapshot = VocabularyStatisticsService.computeSnapshot(context: context, defaults: isolatedDefaults)
        #expect(snapshot.libraryWordsCount >= 5_000)
        let cefrTotalSum = CEFRLevel.allCases.reduce(0) { $0 + (snapshot.cefrProgressByLevel[$1]?.totalCount ?? 0) }
        #expect(cefrTotalSum == snapshot.libraryWordsCount)
        #expect((snapshot.cefrProgressByLevel[.a1]?.totalCount ?? 0) >= 300)
        #expect((snapshot.cefrProgressByLevel[.a2]?.totalCount ?? 0) >= 500)
        #expect((snapshot.cefrProgressByLevel[.b1]?.totalCount ?? 0) >= 700)
        #expect((snapshot.cefrProgressByLevel[.b2]?.totalCount ?? 0) >= 700)
        #expect((snapshot.cefrProgressByLevel[.c1]?.totalCount ?? 0) >= 700)
        #expect((snapshot.cefrProgressByLevel[.c2]?.totalCount ?? 0) >= 500)
    }

    @Test("PronunciationAssessmentEngine scores % accuracy, pinpoints wrong/missing IPA phonemes, and wires into speaking queue")
    func testPronunciationAssessmentPercentageAndPhonemeDiagnostics() throws {
        // 1. Exact pronunciation -> 100%, passed == true, zero phoneme issues
        let exactShare = PronunciationAssessmentEngine.assess(
            targetWord: "share",
            ipaUK: "/ʃeə/",
            ipaUS: "/ʃer/",
            recognizedTranscript: "share",
            accent: .us
        )
        #expect(exactShare.accuracyPercent == 100)
        #expect(exactShare.passed == true)
        #expect(exactShare.issueItems.isEmpty)
        #expect(exactShare.allPhonemes.allSatisfy { $0.quality == .correct })

        // 2. Initial consonant error ("sink" instead of "think") -> flags initial /θ/ heard as /s/, keeps /ɪ/, /ŋ/, /k/ correct
        let mispronouncedThink = PronunciationAssessmentEngine.assess(
            targetWord: "think",
            ipaUS: "/θɪŋk/",
            recognizedTranscript: "sink",
            accent: .us
        )
        #expect(mispronouncedThink.accuracyPercent > 50 && mispronouncedThink.accuracyPercent < 95)
        let thetaIssue = try #require(mispronouncedThink.issueItems.first(where: { $0.symbol == "θ" }))
        #expect(thetaIssue.position == .initial)
        #expect(thetaIssue.spokenSymbol == "s")
        #expect(thetaIssue.feedbackNote?.contains("/θ/") == true)
        #expect(thetaIssue.feedbackNote?.contains("/s/") == true)

        // 3. Dropped ending consonant ("par" instead of "park") -> flags final /k/ as missing
        let droppedEndingPark = PronunciationAssessmentEngine.assess(
            targetWord: "park",
            ipaUS: "/pɑːrk/",
            recognizedTranscript: "par",
            accent: .us
        )
        #expect(droppedEndingPark.accuracyPercent < 85)
        let missingK = try #require(droppedEndingPark.issueItems.first(where: { $0.symbol == "k" }))
        #expect(missingK.quality == .missing)
        #expect(missingK.position == .finalSound)
        #expect(missingK.feedbackNote?.contains("Thiếu âm cuối /k/") == true)

        // 4. Multi-word phrase breakdown ("artificial intelligence") when second word is mispronounced
        let phraseResult = PronunciationAssessmentEngine.assess(
            targetWord: "artificial intelligence",
            recognizedTranscript: "artificial intelligent",
            accent: .us
        )
        #expect(phraseResult.wordBreakdowns.count == 2)
        #expect(phraseResult.wordBreakdowns[0].accuracyPercent == 100)
        #expect(phraseResult.wordBreakdowns[1].accuracyPercent < 100)

        // 5. Speaking item only targets learned words (> New Word) in combined queue and supports non-audio fallback
        let unlearnedNewWord = VocabularyWord(word: "park", partOfSpeech: "verb", ipa: "/pɑːrk/", vietnameseMeaning: "đỗ xe")
        let learnedWord = VocabularyWord(
            word: "share",
            partOfSpeech: "verb",
            ipa: "/ʃer/",
            vietnameseMeaning: "chia sẻ",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue
        )
        let queueWithSpeaking = QuizEngine.buildCombinedInterleavedQueue(
            newWords: [unlearnedNewWord],
            dueReviewWords: [learnedWord],
            allPoolWords: [unlearnedNewWord, learnedWord],
            hasAudio: true,
            includeSpeaking: true,
            seed: 52
        )
        #expect(!queueWithSpeaking.contains(where: { $0.mode == .speakingPronunciation && $0.wordID == unlearnedNewWord.id }))
        let speakingItem = try #require(queueWithSpeaking.first(where: { $0.mode == .speakingPronunciation && $0.wordID == learnedWord.id }))
        #expect(speakingItem.mode.exerciseKind == .speaking)
        let converted = QuizEngine.fallbackNonAudioExercise(
            for: speakingItem,
            word: learnedWord,
            poolMeanings: ["chia sẻ", "đỗ xe"],
            poolEnglishTerms: ["share", "park"]
        )
        #expect(converted.mode.isRecall == true)
    }

    @Test("Mastery requires >= 80% pronunciation accuracy and PDF contextual workbook includes all 10 sections, passages, and 8 error pairs")
    @MainActor
    func testPronunciation80PercentGateAndPDFWorkbookCatalog() throws {
        // 1. Ngưỡng đạt phát âm bắt buộc >= 80%
        #expect(PronunciationAssessmentResult.passingScorePercent == 80)

        let lowScore = PronunciationAssessmentEngine.assess(
            targetWord: "think",
            ipaUS: "/θɪŋk/",
            recognizedTranscript: "sing",
            accent: .us
        )
        #expect(lowScore.accuracyPercent < 80)
        #expect(lowScore.passed == false)

        let passingScore = PronunciationAssessmentEngine.assess(
            targetWord: "think",
            ipaUS: "/θɪŋk/",
            recognizedTranscript: "think",
            accent: .us
        )
        #expect(passingScore.accuracyPercent >= 80)
        #expect(passingScore.passed == true)

        // 2. Từ chưa đạt >= 3 lượt Active Recall cách quãng & >= 2 ngữ cảnh vẫn ở Solid dù speakingPassed;
        // phát âm >= 80% cập nhật `isSpeakingPassed` độc lập và không tự đẩy lên Mastered (§4 & §6)
        let srs = SRSEngine()
        let word = VocabularyWord(
            word: "think",
            partOfSpeech: "verb",
            ipa: "/θɪŋk/",
            vietnameseMeaning: "suy nghĩ",
            speakingPassed: false
        )
        let d0 = Date(timeIntervalSince1970: 1_770_000_000)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: d0, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .familiar)

        let d2 = d0.addingTimeInterval(86400 * 2)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: d2, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .solid)

        // Lượt cách quãng thứ 2 tự nhớ đúng nhưng chỉ mới 1 ngữ cảnh -> vẫn ở Solid
        let d6 = d2.addingTimeInterval(86400 * 4)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallTyping, result: .correctFirstTry, at: d6, sessionID: UUID(), contextFingerprint: "ctx-1")
        #expect(word.memoryLevel == .solid)
        #expect(word.isSpeakingPassed == false)

        // Phát âm < 80% -> không hạ bậc, giữ ở Solid
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .speaking, result: lowScore.passed ? .correctFirstTry : .incorrect, at: d6, sessionID: UUID())
        #expect(word.memoryLevel == .solid)

        // Phát âm >= 80% -> ghi nhận đạt kỹ năng phát âm nhưng tách khỏi điều kiện cứng Mastered
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .speaking, result: passingScore.passed ? .correctFirstTry : .incorrect, at: d6, sessionID: UUID())
        #expect(word.isSpeakingPassed == true)
        #expect(word.memoryLevel == .solid)

        // Lượt ôn đến hạn cách quãng tiếp theo ở ngữ cảnh mới -> lên Mastered (Ngày 11+)
        let d14 = d6.addingTimeInterval(86400 * 8)
        _ = srs.applyLearningAttempt(to: word, exerciseKind: .recallCloze, result: .correctFirstTry, at: d14, sessionID: UUID(), contextFingerprint: "ctx-2")
        #expect(word.memoryLevel == .mastered)

        // 3. Kiểm tra Giáo trình Ngữ cảnh PDF (10 nhóm, 60 cụm, 3 tình huống access, 3 đoạn văn mẫu Mục 11, 8 lỗi sai Mục 12)
        #expect(HuyForumPDFWorkbookCatalog.sections.count == 10)
        #expect(HuyForumPDFWorkbookCatalog.sections.flatMap(\.senseIdentifiers).count == 60)
        #expect(HuyForumPDFWorkbookCatalog.haveAccessToSituations.count == 3)
        #expect(HuyForumPDFWorkbookCatalog.modelPassages.count == 3)
        #expect(HuyForumPDFWorkbookCatalog.commonMistakes.count == 8)

        // 4. Kiểm tra tích hợp trực tiếp vào nội dung từ vựng & bài tập Quiz (không cần nút riêng)
        let pdfOptFor = VocabularyWord(
            word: "opt for",
            partOfSpeech: "Cụm động từ",
            ipa: "",
            vietnameseMeaning: "Chọn một phương án",
            senseIdentifier: "huyforum.s1.opt-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
        let regularEffective = VocabularyWord(
            word: "effective",
            partOfSpeech: "adjective",
            ipa: "/ɪˈfek.tɪv/",
            vietnameseMeaning: "hiệu quả, đạt kết quả"
        )
        let regularAccess = VocabularyWord(
            word: "access",
            partOfSpeech: "noun",
            ipa: "/ˈæk.ses/",
            vietnameseMeaning: "quyền tiếp cận"
        )
        let regularOther = VocabularyWord(
            word: "park",
            partOfSpeech: "verb",
            ipa: "/pɑːrk/",
            vietnameseMeaning: "đỗ xe"
        )

        let optGuide = try #require(HuyForumPDFWorkbookCatalog.contextualGuide(for: pdfOptFor))
        #expect(optGuide.sectionOverview.id == 1)
        #expect(!optGuide.matchingPassages.isEmpty)

        let effectiveGuide = try #require(HuyForumPDFWorkbookCatalog.contextualGuide(for: regularEffective))
        #expect(effectiveGuide.sectionOverview.id == 9)
        #expect(effectiveGuide.mistakeTrap?.id == "err_7_effective_efficient")

        let accessGuide = try #require(HuyForumPDFWorkbookCatalog.contextualGuide(for: regularAccess))
        #expect(accessGuide.accessSituations.count == 3)

        // Hàng đợi học kết hợp tự động sinh câu Passage Cloze (Mục 11) & Error Correction (Mục 12) cho cả từ PDF lẫn từ 5000 từ trùng gốc
        let combinedQueue = QuizEngine.buildCombinedInterleavedQueue(
            newWords: [pdfOptFor, regularOther, regularEffective],
            dueReviewWords: [],
            allPoolWords: [pdfOptFor, regularOther, regularEffective, regularAccess],
            hasAudio: true,
            includeSpeaking: false,
            seed: 88
        )
        let passageItem = try #require(combinedQueue.first(where: { $0.wordID == pdfOptFor.id && $0.mode == .passageContextChoice }))
        #expect(passageItem.mode.expectsEnglishChoice == true)
        #expect(passageItem.expectedAnswer == "opted for")
        #expect((passageItem.completedSentenceTranslation ?? "").contains("Tôi chọn căn hộ gần văn phòng"))

        let errItem = try #require(combinedQueue.first(where: { $0.wordID == regularEffective.id && $0.mode == .errorCorrectionChoice }))
        #expect(errItem.mode.expectsEnglishChoice == true)
        #expect(errItem.expectedAnswer == "The new system is effective in reducing errors.")
        #expect(errItem.multipleChoiceOptions.count >= 3)

        // CEFR classifier phân bổ cụm PDF vào đúng A1..B2 động mà KHÔNG sửa đổi trường `cefrLevel` gốc
        #expect(pdfOptFor.cefrLevel == nil)
        #expect(CEFRLevelClassifier.effectiveCEFRLevel(for: pdfOptFor) == .b1)
    }

    @Test("Combined session mixes diverse content words across collections instead of clustering linking words, and notifications unify format")
    func testMixedVocabularySelectionAvoidsConnectorClusteringAndUnifiesNotifications() throws {
        let colComm = VocabularyTopic(name: "Communication", isDefault: true, isEnabled: true, isInMyLibrary: true, sortOrder: 0)
        let colDaily = VocabularyTopic(name: "Daily Life", isDefault: true, isEnabled: true, isInMyLibrary: true, sortOrder: 1)
        let colCulture = VocabularyTopic(name: "Culture & Heritage", isDefault: false, isEnabled: true, isInMyLibrary: true, sortOrder: 10)
        let colFood = VocabularyTopic(name: "Food & Agriculture", isDefault: false, isEnabled: true, isInMyLibrary: true, sortOrder: 15)
        let colTravel = VocabularyTopic(name: "Tourism & Travel", isDefault: false, isEnabled: true, isInMyLibrary: true, sortOrder: 20)

        let conn1 = VocabularyWord(word: "because of", partOfSpeech: "Giới từ", ipa: "", vietnameseMeaning: "bởi vì", senseIdentifier: "huyforum.s4.because-of", sourceFile: "Huy_Forum_Vocabulary.pdf", topics: [colComm])
        let conn2 = VocabularyWord(word: "the same as", partOfSpeech: "Cụm từ", ipa: "", vietnameseMeaning: "giống như", senseIdentifier: "huyforum.s6.the-same-as", sourceFile: "Huy_Forum_Vocabulary.pdf", topics: [colDaily])
        let conn3 = VocabularyWord(word: "want to", partOfSpeech: "Cụm động từ", ipa: "", vietnameseMeaning: "muốn", senseIdentifier: "huyforum.s1.want-to", sourceFile: "Huy_Forum_Vocabulary.pdf", topics: [colComm])
        let conn4 = VocabularyWord(word: "although", partOfSpeech: "Liên từ", ipa: "", vietnameseMeaning: "mặc dù", cefrLevel: "A1", topics: [colComm])

        let nounMuseum = VocabularyWord(word: "museum", partOfSpeech: "Danh từ", ipa: "/mjuˈziː.əm/", vietnameseMeaning: "viện bảo tàng", cefrLevel: "A1", sourceRowID: 1, topics: [colCulture])
        let verbCook = VocabularyWord(word: "cook", partOfSpeech: "Động từ", ipa: "/kʊk/", vietnameseMeaning: "nấu ăn", cefrLevel: "A1", sourceRowID: 2, topics: [colFood])
        let adjFresh = VocabularyWord(word: "fresh", partOfSpeech: "Tính từ", ipa: "/freʃ/", vietnameseMeaning: "tươi mới", cefrLevel: "A1", sourceRowID: 3, topics: [colFood])
        let verbTravel = VocabularyWord(word: "travel", partOfSpeech: "Động từ", ipa: "/ˈtræv.əl/", vietnameseMeaning: "đi du lịch", cefrLevel: "A1", sourceRowID: 1, topics: [colTravel])

        colComm.words = [conn1, conn3, conn4]
        colDaily.words = [conn2]
        colCulture.words = [nounMuseum]
        colFood.words = [verbCook, adjFresh]
        colTravel.words = [verbTravel]

        let pick1 = QuizEngine.selectWordsForCombinedSession(
            from: [colComm, colDaily, colCulture, colFood, colTravel],
            preferredCEFRLevel: .a1,
            maxNewCount: 3,
            maxDueReviewCount: 2
        )
        #expect(pick1.newWords.count == 3)
        let pickedConnectors = pick1.newWords.filter { QuizEngine.isConnectorOrDiscourseWord($0) }
        #expect(pickedConnectors.count <= 1)
        #expect(QuizEngine.isConnectorOrDiscourseWord(pick1.newWords[0]) == false)

        // Kiểm tra định dạng thông báo đồng nhất giữa từ mới và từ đã học + gom nhóm threadIdentifier
        let newContent = NotificationScheduler.buildStudyReminderContent(word: nounMuseum, soundEnabled: true)
        #expect(newContent.title == "Scrollingo • Nhắc từ mới")
        #expect(newContent.threadIdentifier == NotificationScheduler.studyThreadIdentifier)
        #expect(newContent.attachments.isEmpty)

        let learnedWord = VocabularyWord(
            word: "express",
            partOfSpeech: "verb",
            ipa: "/ɪkˈspres/",
            vietnameseMeaning: "bày tỏ, diễn đạt",
            learningStatusRaw: "reviewing",
            repetitionLevel: 2,
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue
        )
        let reviewContent = NotificationScheduler.buildStudyReminderContent(word: learnedWord, soundEnabled: true)
        #expect(reviewContent.title == "Scrollingo • Ôn từ vựng")
        #expect(reviewContent.threadIdentifier == NotificationScheduler.studyThreadIdentifier)

        // Kiểm tra tạo câu "Chọn từ điền vào chỗ trống" (chip từ) & "Từ nào có nghĩa là..." giống luồng kiểm tra kết hợp
        let clozeSourceWord = VocabularyWord(
            word: "breakfast",
            partOfSpeech: "noun",
            ipa: "/ˈbrek.fəst/",
            vietnameseMeaning: "Bữa sáng",
            exampleSentence: "Everyone gathered to eat a big breakfast.",
            exampleTranslation: "Mọi người tụ họp lại để ăn một bữa sáng thịnh soạn."
        )
        let chipClozeItem = QuizEngine.makeRecognitionItem(
            for: clozeSourceWord,
            poolMeanings: ["Bữa sáng", "Cà phê", "Nước cam", "Bữa tối"],
            poolEnglishTerms: ["breakfast", "coffee", "orange juice", "burger"],
            seed: 4,
            preferReverseOrClozeVariant: true
        )
        #expect(chipClozeItem.mode == .recognitionClozeChoice)
        #expect(chipClozeItem.promptTitle == "Chọn từ điền vào chỗ trống")
        #expect(chipClozeItem.clozeSentence?.contains("[ ______ ]") == true)
        #expect(chipClozeItem.multipleChoiceOptions.contains("breakfast"))

        let reverseItem = QuizEngine.makeRecognitionItem(
            for: clozeSourceWord,
            poolMeanings: ["Bữa sáng", "Cà phê", "Nước cam", "Bữa tối"],
            poolEnglishTerms: ["breakfast", "coffee", "orange juice", "burger"],
            seed: 5,
            preferReverseOrClozeVariant: true
        )
        #expect(reverseItem.mode == .recognitionReverseWord)
        #expect(reverseItem.promptTitle == "Từ nào có nghĩa là \"Bữa sáng\"?")
        #expect(QuickAudioReviewSheet.Mode.allCases.first == .rapidOneMinute)
        #expect(QuickAudioReviewSheet.Mode.rapidOneMinute.rawValue == "Lật thẻ")

        // Kể cả khi từ cũ đã học có nextReviewAt ở tương lai (vừa học xong hôm nay), bật includeSupplementaryLearnedIfNeeded vẫn gộp trực tiếp từ cũ vào phiên học từ mới
        let futureLearned = VocabularyWord(
            word: "orange juice",
            partOfSpeech: "noun",
            ipa: "/ˈɔːr.ɪndʒ dʒuːs/",
            vietnameseMeaning: "Nước cam",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            cefrLevel: "A2",
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            nextReviewAt: Date().addingTimeInterval(86_400),
            topics: [colFood]
        )
        colFood.words.append(futureLearned)

        let combinedWithFutureLearned = QuizEngine.selectWordsForCombinedSession(
            from: [colCulture, colFood, colTravel],
            preferredCEFRLevel: .a1,
            maxNewCount: 3,
            maxDueReviewCount: 2,
            includeSupplementaryLearnedIfNeeded: true
        )
        #expect(combinedWithFutureLearned.newWords.count == 3)
        #expect(combinedWithFutureLearned.dueReviewWords.contains(where: { $0.id == futureLearned.id }))

        // Kiểm tra hàng đợi Luyện nghe ngữ cảnh cho Tab Luyện tập
        let listeningPool = [futureLearned, clozeSourceWord, nounMuseum, verbCook, adjFresh]
        let listeningQueue = QuizEngine.buildListeningPracticeQueue(
            for: [futureLearned, clozeSourceWord],
            allPoolWords: listeningPool,
            seed: 93
        )
        #expect(listeningQueue.count >= 4)
        #expect(listeningQueue.allSatisfy { $0.mode.isListening })
        #expect(listeningQueue.contains(where: { $0.mode == .listeningSentenceChooseWord || $0.mode == .listeningChooseWord }))
        #expect(listeningQueue.contains(where: { $0.mode == .listeningDictation }))
    }
}
