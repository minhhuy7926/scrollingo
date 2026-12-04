import Foundation
import SwiftData
import Testing
#if canImport(UIKit)
import UIKit
import SwiftUI
#endif
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif
#if canImport(ManagedSettingsUI)
import ManagedSettingsUI
#endif
@testable import VocabShield

@Suite("Vocabulary CRUD & Data Integrity Tests")
struct VocabularyCRUDTests {

    @Test("Creating a vocabulary word with complete attributes persists accurately")
    @MainActor
    func testCreateVocabularyWord() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let word = VocabularyWord(
            word: "Resilience",
            partOfSpeech: "noun",
            ipa: "/rɪˈzɪl.jəns/",
            vietnameseMeaning: "Khả năng phục hồi, kiên cường",
            englishDefinition: "The capacity to recover quickly from difficulties.",
            exampleSentence: "Her resilience helped her overcome the setback.",
            exampleTranslation: "Sự kiên cường giúp cô ấy vượt qua trở ngại.",
            isFavorite: true
        )
        context.insert(word)
        try context.save()

        let descriptor = FetchDescriptor<VocabularyWord>(predicate: #Predicate { $0.word == "Resilience" })
        let fetched = try context.fetch(descriptor)

        #expect(fetched.count == 1)
        let savedWord = try #require(fetched.first)
        #expect(savedWord.word == "Resilience")
        #expect(savedWord.partOfSpeech == "noun")
        #expect(savedWord.ipa == "/rɪˈzɪl.jəns/")
        #expect(savedWord.isFavorite == true)
        #expect(savedWord.learningStatusRaw == "new")
        #expect(savedWord.repetitionLevel == 0)
    }

    @Test("A word can be associated with multiple topics without duplicating records")
    @MainActor
    func testMultiTopicAssociation() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let topic1 = VocabularyTopic(name: "Tech Work", iconName: "laptopcomputer", colorHex: "6366F1")
        let topic2 = VocabularyTopic(name: "Career", iconName: "briefcase.fill", colorHex: "D4AF37")
        context.insert(topic1)
        context.insert(topic2)
        try context.save()

        let word = VocabularyWord(
            word: "Synergy",
            partOfSpeech: "noun",
            ipa: "/ˈsɪn.ə.dʒi/",
            vietnameseMeaning: "Hiệu ứng kết hợp",
            topics: [topic1, topic2]
        )
        context.insert(word)
        try context.save()

        let descriptor = FetchDescriptor<VocabularyWord>(predicate: #Predicate { $0.word == "Synergy" })
        let fetched = try #require(try context.fetch(descriptor).first)

        #expect(fetched.topics.count == 2)
        let topicNames = Set(fetched.topics.map { $0.name })
        #expect(topicNames.contains("Tech Work"))
        #expect(topicNames.contains("Career"))
    }

    @Test("Updating a word's meaning and favorite state preserves object identity")
    @MainActor
    func testUpdateWord() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let word = VocabularyWord(
            word: "Ambiguity",
            partOfSpeech: "noun",
            ipa: "/ˌæm.bɪˈɡjuː.ə.ti/",
            vietnameseMeaning: "Sự mơ hồ",
            isFavorite: false
        )
        context.insert(word)
        try context.save()

        // Modify
        word.vietnameseMeaning = "Sự nhập nhằng, đa nghĩa"
        word.isFavorite = true
        word.repetitionLevel = 2
        try context.save()

        let descriptor = FetchDescriptor<VocabularyWord>(predicate: #Predicate { $0.word == "Ambiguity" })
        let fetched = try #require(try context.fetch(descriptor).first)

        #expect(fetched.vietnameseMeaning == "Sự nhập nhằng, đa nghĩa")
        #expect(fetched.isFavorite == true)
        #expect(fetched.repetitionLevel == 2)
    }

    @Test("Deleting a word cascade-deletes its review records")
    @MainActor
    func testCascadeDeleteReviewRecords() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let word = VocabularyWord(
            word: "Transient",
            partOfSpeech: "adjective",
            ipa: "/ˈtræn.zi.ənt/",
            vietnameseMeaning: "Tạm thời, thoáng qua"
        )
        context.insert(word)

        let record1 = ReviewRecord(resultTypeRaw: "correctFirstTry", timeTakenSeconds: 3.5, userResponse: "Transient", word: word)
        let record2 = ReviewRecord(resultTypeRaw: "correctWithHint", timeTakenSeconds: 6.2, userResponse: "Transient", word: word)
        context.insert(record1)
        context.insert(record2)
        try context.save()

        let recordDescriptor = FetchDescriptor<ReviewRecord>()
        #expect(try context.fetch(recordDescriptor).count == 2)

        // Delete word
        context.delete(word)
        try context.save()

        let remainingWords = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(remainingWords.isEmpty)

        let remainingRecords = try context.fetch(recordDescriptor)
        #expect(remainingRecords.isEmpty)
    }

    @Test("AudioService initializes cleanly and conforms to AudioPlaying protocol")
    @MainActor
    func testAudioService() {
        let audio = AudioService.shared
        #expect(audio.isSpeaking == false)
        //Ensure calling stop does not crash
        audio.stop()
        #expect(audio.isSpeaking == false)
    }

    // MARK: - V15.0 Collection & Three-Stage Mastery Engine Tests (TC01–TC24)

    @Test("TC01-TC08: Collection CRUD, multi-collection membership, enable/disable filtering, and built-in add without duplication")
    @MainActor
    func testCollectionLifecycleAndStudyFiltering() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        // TC01: Tạo Collection
        let customCol = VocabularyTopic(
            name: "Nội thất phòng khách",
            iconName: "building.2.fill",
            colorHex: "D4AF37",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.userCreated.rawValue
        )
        context.insert(customCol)
        try context.save()
        #expect(customCol.isBuiltIn == false)
        #expect(customCol.isEnabledForStudy == true)

        // TC02: Sửa tên Collection
        customCol.name = "Nội thất cao cấp"
        try context.save()
        #expect(customCol.displayTitle == "Nội thất cao cấp")

        // TC03 & TC04: Thêm từ và gắn vào nhiều Collection mà không nhân đôi bản ghi từ
        let secondCol = VocabularyTopic(
            name: "Kiến trúc nhà ở",
            iconName: "house.fill",
            colorHex: "6366F1",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true
        )
        context.insert(secondCol)

        let furniture = VocabularyWord(
            word: "Furniture",
            partOfSpeech: "noun",
            ipa: "/ˈfɜː.nɪ.tʃər/",
            vietnameseMeaning: "Nội thất",
            exampleSentence: "They bought wooden furniture.",
            exampleTranslation: "Họ đã mua đồ nội thất gỗ.",
            multipleChoicePassed: true,
            writingPassed: false,
            speakingPassed: false,
            topics: [customCol, secondCol]
        )
        context.insert(furniture)
        try context.save()

        #expect(furniture.topics.count == 2)
        #expect(furniture.isEligibleForActiveStudy == true)

        // TC05 & TC06: Tắt cả 2 Collection chứa từ "Furniture" -> không làm mất dữ liệu nhưng loại bỏ từ khỏi buổi học mới
        customCol.isEnabledForStudy = false
        // Khi 1 Collection còn bật (secondCol), từ vẫn đủ điều kiện học (§4.1)
        #expect(furniture.isEligibleForActiveStudy == true)

        secondCol.isEnabledForStudy = false
        try context.save()
        // Khi tất cả Collection chứa từ đều tắt -> loại khỏi buổi học mới
        #expect(furniture.isEligibleForActiveStudy == false)
        #expect(furniture.isMultipleChoicePassed == true) // Không mất tiến độ đã đạt (TC05)

        let selectionWhenDisabled = QuizEngine.selectWordsForDailySession(allWords: [furniture])
        #expect(selectionWhenDisabled.combined.isEmpty)

        // TC07: Bật lại Collection giữ nguyên tiến độ
        customCol.isEnabledForStudy = true
        #expect(furniture.isEligibleForActiveStudy == true)
        #expect(furniture.completedStageCount == 1)

        // TC08: Thêm built-in Collection từ Explore không tạo bản sao trùng nếu từ đã có trong DB
        let allTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let archTopic = try #require(allTopics.first(where: { $0.name == "Architecture" }))
        SampleVocabularySeeder.ensureBuiltInWordsForCollection(archTopic, context: context)
        let firstCount = try context.fetch(FetchDescriptor<VocabularyWord>()).filter { $0.word.lowercased() == "furniture" }.count
        #expect(firstCount == 1)

        // Gọi lại lần 2 cũng không nhân đôi
        SampleVocabularySeeder.ensureBuiltInWordsForCollection(archTopic, context: context)
        let secondCount = try context.fetch(FetchDescriptor<VocabularyWord>()).filter { $0.word.lowercased() == "furniture" }.count
        #expect(secondCount == 1)
    }

    @Test("TC09-TC19: Three-Stage Mastery Engine requires Multiple Choice + Writing + Speaking before marking Learned")
    @MainActor
    func testThreeStageMasteryEngineAndRetryQueue() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()

        let word = VocabularyWord(
            word: "Furniture",
            partOfSpeech: "noun",
            ipa: "/ˈfɜː.nɪ.tʃər/",
            vietnameseMeaning: "Nội thất",
            exampleSentence: "Wooden furniture is durable.",
            exampleTranslation: "Nội thất gỗ rất bền.",
            multipleChoicePassed: false,
            writingPassed: false,
            speakingPassed: false
        )
        context.insert(word)
        try context.save()

        #expect(word.masteryLevel == .new)
        #expect(word.hasCompletedAllThreeStages == false)

        // TC10: Multiple Choice sai -> chưa Passed
        #expect(QuizEngine.evaluateMultipleChoice(selectedOption: "Sức khỏe", correctMeaning: "Nội thất") == false)
        let mcFail = srs.applyStageAttempt(to: word, stage: .multipleChoice, isCorrect: false, userResponse: "Sức khỏe")
        #expect(mcFail.didJustReachLearned == false)
        #expect(word.isMultipleChoicePassed == false)
        #expect(word.masteryLevel == .learning)

        // TC09: Multiple Choice đúng -> Passed Stage 1
        #expect(QuizEngine.evaluateMultipleChoice(selectedOption: "Nội thất", correctMeaning: "Nội thất") == true)
        let mcPass = srs.applyStageAttempt(to: word, stage: .multipleChoice, isCorrect: true, userResponse: "Nội thất")
        #expect(mcPass.didJustReachLearned == false)
        #expect(word.isMultipleChoicePassed == true)
        #expect(word.hasCompletedAllThreeStages == false)

        // TC12: Writing sai -> chưa Passed Stage 2, nhưng KHÔNG xóa thành tích Stage 1 (§6)
        let writeEvalFail = QuizEngine.evaluate(userAnswer: "furnitur", targetWord: "Furniture")
        #expect(writeEvalFail == .incorrect)
        _ = srs.applyStageAttempt(to: word, stage: .writing, isCorrect: false, userResponse: "furnitur")
        #expect(word.isMultipleChoicePassed == true)
        #expect(word.isWritingPassed == false)

        // TC11 & TC15: Writing tự nhớ đúng độc lập -> lên Familiar và đánh dấu Đã nhớ (không cần chờ Speaking)
        let writeEvalPass = QuizEngine.evaluate(userAnswer: "  furniture ", targetWord: "Furniture")
        #expect(writeEvalPass == .correctFirstTry)
        let writePass = srs.applyStageAttempt(to: word, stage: .writing, isCorrect: true, userResponse: "furniture")
        #expect(writePass.didJustReachLearned == true)
        #expect(word.isWritingPassed == true)
        #expect(word.isLearned == true)
        #expect(word.memoryLevel == .familiar)
        #expect(word.masteryLevel == .learned)
        #expect(word.learnedAt != nil)

        // TC14: Speaking sai vẫn ghi nhận lịch sử luyện nói tuỳ chọn mà không hạ mất cấp Familiar vừa đạt
        #expect(QuizEngine.evaluateSpeakingTranscript(transcript: "future", targetWord: "Furniture") == false)
        var queue = QuizEngine.buildThreeStageQueue(for: [word], allPoolWords: [word])
        #expect(queue.count >= 1)
        let failedSpeakingItem = try #require(queue.first(where: { $0.stage == .speaking }) ?? queue.first)
        QuizEngine.reinsertFailedStageItem(failedSpeakingItem, into: &queue, currentIndex: 0, poolMeanings: ["Nội thất"])
        #expect(queue.last?.attemptNumber == 2)

        // Speaking đúng ghi nhận thêm speakingPassed (phần luyện sâu)
        #expect(QuizEngine.evaluateSpeakingTranscript(transcript: "wooden furniture is durable", targetWord: "Furniture") == true)
        _ = srs.applyStageAttempt(to: word, stage: .speaking, isCorrect: true, userResponse: "furniture")
        #expect(word.isSpeakingPassed == true)
        #expect(word.memoryLevel == .familiar)
        #expect(word.nextReviewAt > Date())

        // §7: Nếu từ đã Familiar nhưng làm sai khi ôn SRS -> ghi nhận lapse, hẹn ôn sớm 1 ngày, giữ không tụt về New Word
        _ = srs.applyStageAttempt(to: word, stage: .writing, isCorrect: false, userResponse: "wrong")
        #expect(word.isLearned == true)
        #expect(word.learnedAt != nil)
        #expect((word.lapseCount ?? 0) == 1)
        #expect(word.intervalDays == 1)
    }

    @Test("TC08-TC34: V17.0 Four Memory Levels, Bulk Add up to 5 words, Suggestions, Topic tags, Core Edit Invalidation, and Session Failure Limit")
    @MainActor
    func testV17BulkAddSuggestionsFourLevelsAndSessionRules() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()

        let interiorCol = VocabularyTopic(
            name: "Nội thất",
            iconName: "building.2.fill",
            colorHex: "D4AF37",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true
        )
        context.insert(interiorCol)
        try context.save()

        // TC16-TC20: Bulk input parsing (1, 3, 5 words, max 5 cap, multiline paste, trim, deduplicate, keep phrases intact)
        let pastedMultiline = """
          hello  
        furniture
        balcony

        disease
        appointment
        furniture
        extra sixth word
        """
        let lookup = SampleVocabularySeeder.lookupSuggestions(for: pastedMultiline)
        #expect(lookup.items.count == 5)
        #expect(lookup.overflowCount == 1)
        #expect(lookup.duplicates == ["furniture"])

        // TC21: Авто-suggestions populate POS, IPA, meaning, CEFR, explanation, and multi-sense
        let helloItem = try #require(lookup.items.first(where: { $0.term == "hello" }))
        #expect(helloItem.activeSense.partOfSpeech == "interjection")
        #expect(helloItem.activeSense.cefrLevel == "A1")
        #expect(helloItem.activeSense.vietnameseMeaning == "xin chào")
        #expect(!helloItem.activeSense.explanation.isEmpty)

        let appointmentItem = try #require(lookup.items.first(where: { $0.term == "appointment" }))
        #expect(appointmentItem.senses.count >= 2)

        // TC22-TC28: Edit suggestion, attach multiple Topic tags, and save batch without duplicating
        var mutableItems = lookup.items
        mutableItems[0].activeSense.explanation = "Lời chào thân thiện khi gặp nhau."
        let savedBatch = SampleVocabularySeeder.saveBulkSuggestions(
            mutableItems,
            to: interiorCol,
            topicTags: ["Nội thất", "Sức khỏe"],
            context: context
        )
        #expect(savedBatch.count == 5)
        #expect(interiorCol.words.count == 5)

        // Calling saveBulkSuggestions again does not create duplicate word records (TC23)
        let savedAgain = SampleVocabularySeeder.saveBulkSuggestions(
            mutableItems,
            to: interiorCol,
            topicTags: ["Thiết kế"],
            context: context
        )
        #expect(savedAgain.count == 5)
        let allWordsInDB = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(allWordsInDB.count == 5)

        let furnitureWord = try #require(allWordsInDB.first(where: { $0.word.lowercased() == "furniture" }))
        #expect(furnitureWord.topicTags.count == 3)
        #expect(furnitureWord.compactMetadataLine == "Danh từ · A2 · đồ nội thất")

        // TC29: Removing a Topic tag does not delete VocabularyWord
        furnitureWord.topicTags.removeAll(where: { $0 == "Sức khỏe" })
        try context.save()
        #expect(try context.fetch(FetchDescriptor<VocabularyWord>()).count == 5)

        // TC09-TC12 & TC33-TC34: 4 Memory Levels (New Word -> Familiar nhờ tự nhớ -> Solid -> Mastered qua các lượt cách quãng)
        #expect(furnitureWord.memoryLevel == .newWord)
        let v17Day0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = srs.applyStageAttempt(to: furnitureWord, stage: .multipleChoice, isCorrect: true, userResponse: "đồ nội thất", at: v17Day0, sessionID: UUID())
        #expect(furnitureWord.memoryLevel == .newWord) // Nhận diện đúng chưa lên Familiar
        _ = srs.applyStageAttempt(to: furnitureWord, stage: .writing, isCorrect: true, userResponse: "furniture", at: v17Day0, sessionID: UUID())
        #expect(furnitureWord.memoryLevel == .familiar) // Tự nhớ đúng độc lập lên Familiar

        // Next spaced SRS reviews advance Familiar (Day 1) -> Solid (Day 4), speaking stays independent, and Mastered requires >= 2 distinct contexts at Day 11
        _ = srs.applyStageAttempt(to: furnitureWord, stage: .writing, isCorrect: true, userResponse: "furniture", at: v17Day0.addingTimeInterval(86400), sessionID: UUID())
        #expect(furnitureWord.memoryLevel == .solid)
        _ = srs.applyStageAttempt(to: furnitureWord, stage: .writing, isCorrect: true, userResponse: "furniture", at: v17Day0.addingTimeInterval(86400 * 4), sessionID: UUID())
        #expect(furnitureWord.memoryLevel == .solid)
        _ = srs.applyStageAttempt(to: furnitureWord, stage: .speaking, isCorrect: true, userResponse: "furniture", at: v17Day0.addingTimeInterval(86400 * 4), sessionID: UUID())
        #expect(furnitureWord.isSpeakingPassed == true)
        #expect(furnitureWord.memoryLevel == .solid)
        _ = srs.applyLearningAttempt(
            to: furnitureWord,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            userResponse: "furniture",
            at: v17Day0.addingTimeInterval(86400 * 11),
            sessionID: UUID(),
            contextFingerprint: "ctx-2"
        )
        #expect(furnitureWord.memoryLevel == .mastered)

        // TC14 & §7: Editing core spelling/meaning invalidates relevant stages so stale Passed is not silently kept
        let oldSpelling = furnitureWord.word
        let oldMeaning = furnitureWord.vietnameseMeaning
        furnitureWord.word = "armchair"
        furnitureWord.vietnameseMeaning = "ghế bành"
        furnitureWord.invalidateStagesForCoreContentEdit(oldWord: oldSpelling, oldMeaning: oldMeaning)
        #expect(furnitureWord.memoryLevel == .newWord)
        #expect(!furnitureWord.reviewRecords.isEmpty) // Review history preserved

        // TC30 & TC31: Queue mixes MC & Writing first and places Speaking at the end
        let builtQueue = QuizEngine.buildThreeStageQueue(for: savedBatch, allPoolWords: savedBatch)
        let speakingIndices = builtQueue.enumerated().compactMap { $0.element.stage == .speaking ? $0.offset : nil }
        let nonSpeakingIndices = builtQueue.enumerated().compactMap { $0.element.stage != .speaking ? $0.offset : nil }
        if let maxNonSpeaking = nonSpeakingIndices.max(), let minSpeaking = speakingIndices.min() {
            #expect(maxNonSpeaking < minSpeaking)
        }

        // TC32: Failing > 3 times (4th failure) in a session marks Not Remembered in session
        let balconyWord = try #require(allWordsInDB.first(where: { $0.word.lowercased() == "balcony" }))
        _ = srs.applyStageAttempt(to: balconyWord, stage: .writing, isCorrect: false, sessionFailCountForWord: 0)
        _ = srs.applyStageAttempt(to: balconyWord, stage: .writing, isCorrect: false, sessionFailCountForWord: 1)
        _ = srs.applyStageAttempt(to: balconyWord, stage: .writing, isCorrect: false, sessionFailCountForWord: 2)
        let fourthFail = srs.applyStageAttempt(to: balconyWord, stage: .writing, isCorrect: false, sessionFailCountForWord: 3)
        #expect(fourthFail.isMarkedNotRememberedInSession == true)
        #expect(fourthFail.didJustReachLearned == false)
        #expect(balconyWord.memoryLevel == .newWord)
    }

    @Test("V18.0: Built-in catalog populates non-empty IELTS/TOEIC collections and custom sort order persists")
    @MainActor
    func testV18BuiltInCatalogAndCollectionSortOrder() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: context)
        let topics = try context.fetch(FetchDescriptor<VocabularyTopic>())

        let ielts = try #require(topics.first(where: { $0.name == "IELTS" }))
        let toeic = try #require(topics.first(where: { $0.name == "TOEIC" }))
        #expect(!ielts.words.isEmpty)
        #expect(!toeic.words.isEmpty)
        #expect(ielts.isBuiltIn == true)
        #expect(ielts.isAddedToLibrary == false)

        // Sắp xếp thứ tự Collection tùy chọn
        ielts.sortOrder = 1
        toeic.sortOrder = 0
        try context.save()
        #expect(toeic.effectiveSortOrder < ielts.effectiveSortOrder)
    }

    // MARK: - V19.0 New Word Familiarization & Science-Informed Learning Engine (TC01-TC27)

    @Test("V19.0 TC01-TC08: Familiarization flow marks ReadyForPractice without premature Familiar promotion and persists")
    @MainActor
    func testV19_TC01_TC08_NewWordFamiliarizationAndPersistence() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let collection = VocabularyTopic(name: "Công nghệ thông tin", iconName: "cpu", colorHex: "2563EB", isInMyLibrary: true)
        context.insert(collection)

        let lookup = SampleVocabularySeeder.lookupSuggestions(for: "reliable\nbook")
        #expect(lookup.items.count == 2)
        let saved = SampleVocabularySeeder.saveBulkSuggestions(lookup.items, to: collection, topicTags: [], context: context)
        #expect(saved.count == 2)

        let reliable = try #require(saved.first(where: { $0.word.lowercased() == "reliable" }))
        let book = try #require(saved.first(where: { $0.word.lowercased() == "book" }))

        // TC01-TC04: Unseen New Word requires Familiarization and holds 6-layer content
        #expect(reliable.needsFamiliarization == true)
        #expect(reliable.familiarizationState == .unseen)
        #expect(!reliable.collocations.isEmpty)
        #expect(!reliable.explanationText.isEmpty)
        #expect(reliable.commonMistakeTip != nil)

        // TC05: Marking Familiarized ("Tiếp tục") does NOT change WordMemoryLevel or repetitionLevel
        reliable.markFamiliarized(at: Date())
        try context.save()
        #expect(reliable.familiarizationState == .readyForPractice)
        #expect(reliable.needsFamiliarization == false)
        #expect(reliable.introducedAt != nil)
        #expect(reliable.memoryLevel == .newWord)
        #expect(reliable.repetitionLevel == 0)
        #expect(reliable.correctCount == 0)

        // TC06-TC08: Re-fetching persisted state separates already-familiarized vs unseen New Words
        let refetched = try context.fetch(FetchDescriptor<VocabularyWord>())
        let unseenQueue = refetched.filter { $0.needsFamiliarization }
        #expect(unseenQueue.count == 1)
        #expect(unseenQueue.first?.id == book.id)
    }

    @Test("V19.0 TC09-TC10: Deterministic seeded interleaving avoids consecutive identical words and puts Speaking last")
    @MainActor
    func testV19_TC09_TC10_DeterministicInterleavingAndSpeakingLast() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let words = [
            VocabularyWord(word: "reliable", partOfSpeech: "adjective", ipa: "/rɪˈlaɪ.ə.bəl/", vietnameseMeaning: "đáng tin cậy"),
            VocabularyWord(word: "improve", partOfSpeech: "verb", ipa: "/ɪmˈpruːv/", vietnameseMeaning: "cải thiện"),
            VocabularyWord(word: "deadline", partOfSpeech: "noun", ipa: "/ˈded.laɪn/", vietnameseMeaning: "hạn chót")
        ]
        for w in words {
            w.markFamiliarized()
            context.insert(w)
        }
        try context.save()

        let queueRun1 = QuizEngine.buildThreeStageQueue(for: words, allPoolWords: words, includeSpeaking: true, seed: 2026)
        let queueRun2 = QuizEngine.buildThreeStageQueue(for: words, allPoolWords: words, includeSpeaking: true, seed: 2026)

        // TC09: Identical seed -> deterministic sequence & options
        #expect(queueRun1.map(\.wordID) == queueRun2.map(\.wordID))
        #expect(queueRun1.map(\.stage) == queueRun2.map(\.stage))
        #expect(queueRun1.count == 9) // 3 words x 3 stages

        // Phase 1 mixes MC and Writing with no two adjacent items for the same word
        let nonSpeaking = queueRun1.filter { $0.stage != .speaking }
        #expect(nonSpeaking.contains(where: { $0.stage == .multipleChoice }))
        #expect(nonSpeaking.contains(where: { $0.stage == .writing }))
        for idx in 1..<nonSpeaking.count {
            #expect(nonSpeaking[idx].wordID != nonSpeaking[idx - 1].wordID)
        }

        // TC10: All Speaking items are strictly at the end
        let speakingIndices = queueRun1.enumerated().compactMap { $0.element.stage == .speaking ? $0.offset : nil }
        let nonSpeakingIndices = queueRun1.enumerated().compactMap { $0.element.stage != .speaking ? $0.offset : nil }
        #expect(try #require(nonSpeakingIndices.max()) < #require(speakingIndices.min()))
    }

    @Test("V19.0 TC11-TC17: Error cap (>3 fails), 4 levels, Day 1->3->7->14->30 SRS, lapse regression, and single-session guard")
    @MainActor
    func testV19_TC11_TC17_ErrorCapCircularSRSAndSingleSessionGuard() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let day0 = Date(timeIntervalSince1970: 1_700_000_000)

        // TC11: 4th error marks Not Remembered in session without wiping review history
        let hardWord = VocabularyWord(word: "hypothesis", partOfSpeech: "noun", ipa: "/haɪˈpɒθ.ə.sɪs/", vietnameseMeaning: "giả thuyết")
        hardWord.markFamiliarized(at: day0)
        context.insert(hardWord)

        for priorFail in 0..<3 {
            let res = srs.applyStageAttempt(to: hardWord, stage: .writing, isCorrect: false, sessionFailCountForWord: priorFail, at: day0)
            #expect(res.isMarkedNotRememberedInSession == false)
        }
        let fourth = srs.applyStageAttempt(to: hardWord, stage: .writing, isCorrect: false, sessionFailCountForWord: 3, at: day0)
        #expect(fourth.isMarkedNotRememberedInSession == true)
        #expect(hardWord.isMarkedNotRememberedInSession == true)
        #expect(hardWord.reviewRecords.count == 4)
        #expect(hardWord.memoryLevel == .newWord)

        // TC12-TC15 & TC17: 3 stages in single sessionID reach Familiar with Day 1 interval and CANNOT jump to Mastered in same session
        let progressWord = VocabularyWord(word: "sustainable", partOfSpeech: "adjective", ipa: "/səˈsteɪ.nə.bəl/", vietnameseMeaning: "bền vững")
        progressWord.markFamiliarized(at: day0)
        context.insert(progressWord)

        let session1 = UUID()
        _ = srs.applyStageAttempt(to: progressWord, stage: .multipleChoice, isCorrect: true, at: day0, sessionID: session1)
        #expect(progressWord.memoryLevel == .newWord) // Nhận diện chưa lên Familiar
        let completedRecall = srs.applyStageAttempt(to: progressWord, stage: .writing, isCorrect: true, at: day0, sessionID: session1)
        #expect(completedRecall.didJustReachLearned == true)
        #expect(progressWord.memoryLevel == .familiar)
        #expect(progressWord.intervalDays == 1) // Day 1 initial interval (TC14)
        _ = srs.applyStageAttempt(to: progressWord, stage: .speaking, isCorrect: true, at: day0, sessionID: session1)
        #expect(progressWord.memoryLevel == .familiar)

        // Attempt another pass inside the SAME session1 -> single-session guard prevents jumping past Familiar (TC17)
        _ = srs.applyStageAttempt(to: progressWord, stage: .writing, isCorrect: true, at: day0, sessionID: session1)
        #expect(progressWord.memoryLevel == .familiar)

        // TC15: Subsequent distinct spaced sessions advance 1 (Familiar) -> 3 (Solid) -> 7 (Solid) -> 14 (Mastered across >= 2 contexts) -> 30
        let day1 = day0.addingTimeInterval(86400)
        _ = srs.applyStageAttempt(to: progressWord, stage: .writing, isCorrect: true, at: day1, sessionID: UUID())
        #expect(progressWord.memoryLevel == .solid)
        #expect(progressWord.intervalDays == 3)

        let day4 = day1.addingTimeInterval(86400 * 3)
        _ = srs.applyStageAttempt(to: progressWord, stage: .writing, isCorrect: true, at: day4, sessionID: UUID())
        #expect(progressWord.memoryLevel == .solid)
        #expect(progressWord.intervalDays == 7)

        let day11 = day4.addingTimeInterval(86400 * 7)
        _ = srs.applyLearningAttempt(
            to: progressWord,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            at: day11,
            sessionID: UUID(),
            contextFingerprint: "ctx-2"
        )
        #expect(progressWord.memoryLevel == .mastered)
        #expect(progressWord.intervalDays == 14)

        let day25 = day11.addingTimeInterval(86400 * 14)
        _ = srs.applyStageAttempt(to: progressWord, stage: .writing, isCorrect: true, at: day25, sessionID: UUID())
        #expect(progressWord.intervalDays == 30)

        // TC16: Failing during Mastered review records lapse, steps down 1 level (Solid), and shortens interval to 1 day
        _ = srs.applyStageAttempt(to: progressWord, stage: .writing, isCorrect: false, at: day25.addingTimeInterval(86400 * 30), sessionID: UUID())
        #expect((progressWord.lapseCount ?? 0) == 1)
        #expect(progressWord.memoryLevel == .solid)
        #expect(progressWord.intervalDays == 1)
    }

    @Test("V19.0 TC18-TC21: Contextual examples by collection, multi-sense isolation, VN Trap, and zero hallucination")
    @MainActor
    func testV19_TC18_TC21_ContextualExamplesMultiSenseAndUnknownGuard() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let workCollection = VocabularyTopic(name: "Công việc", iconName: "briefcase", colorHex: "2563EB", isInMyLibrary: true)
        let techCollection = VocabularyTopic(name: "Công nghệ thông tin", iconName: "cpu", colorHex: "0EA5E9", isInMyLibrary: true)
        context.insert(workCollection)
        context.insert(techCollection)

        // TC18: Same word "reliable" gets domain-specific example per collection
        let reliableLookup = SampleVocabularySeeder.lookupSuggestions(for: "reliable")
        let workSaved = SampleVocabularySeeder.saveBulkSuggestions(reliableLookup.items, to: workCollection, topicTags: [], context: context)
        let workWord = try #require(workSaved.first)
        #expect(workWord.exampleSentence == "We need a reliable supplier.")

        let techContextual = SampleVocabularySeeder.contextualExample(for: workWord, preferredCollectionName: "Công nghệ thông tin")
        #expect(techContextual.sentence == "The application needs a reliable network connection.")

        // TC19: Verified VN Trap for "furniture"
        let furnitureSense = try #require(SampleVocabularySeeder.builtInSenses(for: "furniture").first)
        #expect(furnitureSense.commonMistakeTip?.contains("a piece of furniture") == true)

        // TC20: Multi-sense isolation for "book" (noun vs verb)
        let bookSenses = SampleVocabularySeeder.builtInSenses(for: "book")
        #expect(bookSenses.count >= 2)
        let nounSense = try #require(bookSenses.first(where: { $0.partOfSpeech == "noun" }))
        let verbSense = try #require(bookSenses.first(where: { $0.partOfSpeech == "verb" }))
        #expect(nounSense.senseIdentifier == "book.noun.1")
        #expect(verbSense.senseIdentifier == "book.verb.1")
        #expect(nounSense.exampleSentence != verbSense.exampleSentence)
        #expect(nounSense.collocations != verbSense.collocations)

        // TC21: Unknown word never fabricates CEFR, collocations, or VN Trap
        let unknownSense = try #require(SampleVocabularySeeder.builtInSenses(for: "xyloflux99").first)
        #expect(unknownSense.cefrLevel == nil)
        #expect(unknownSense.collocations.isEmpty)
        #expect(unknownSense.commonMistakeTip == nil)
    }

    @Test("V19.0 TC22-TC27: Collection 4-level counts, Shield Unlock priority + fallback, and core edit invalidation")
    @MainActor
    func testV19_TC22_TC27_CollectionCountsShieldUnlockPriorityAndMigration() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let collection = VocabularyTopic(name: "IELTS Focus", iconName: "sparkles", colorHex: "6366F1", isInMyLibrary: true)
        context.insert(collection)

        let wNewUnseen = VocabularyWord(word: "novelty", partOfSpeech: "noun", ipa: "/ˈnɒv.əl.ti/", vietnameseMeaning: "sự mới mẻ", topics: [collection])
        let wFamiliar = VocabularyWord(
            word: "fluent", partOfSpeech: "adjective", ipa: "/ˈfluː.ənt/", vietnameseMeaning: "trôi chảy",
            learningStatusRaw: "reviewing", repetitionLevel: 3, multipleChoicePassed: true, writingPassed: true, speakingPassed: true, topics: [collection]
        )
        let wSolid = VocabularyWord(
            word: "coherent", partOfSpeech: "adjective", ipa: "/kəʊˈhɪə.rənt/", vietnameseMeaning: "mạch lạc",
            learningStatusRaw: "reviewing", repetitionLevel: 4, multipleChoicePassed: true, writingPassed: true, speakingPassed: true, topics: [collection]
        )
        let wMastered = VocabularyWord(
            word: "eloquent", partOfSpeech: "adjective", ipa: "/ˈel.ə.kwənt/", vietnameseMeaning: "hùng biện",
            learningStatusRaw: "mastered", repetitionLevel: 5, multipleChoicePassed: true, writingPassed: true, speakingPassed: true, topics: [collection]
        )
        for w in [wNewUnseen, wFamiliar, wSolid, wMastered] { context.insert(w) }
        try context.save()

        // TC22-TC23: Strictly 4 memory levels summing accurately
        #expect(collection.wordCount(for: .newWord) == 1)
        #expect(collection.wordCount(for: .familiar) == 1)
        #expect(collection.wordCount(for: .solid) == 1)
        #expect(collection.wordCount(for: .mastered) == 1)
        #expect(collection.words.count == 4)

        // TC24: Shield Unlock prioritizes already-familiarized words (all 3 from Familiar/Solid/Mastered, skipping unseen New Word)
        let all = [wNewUnseen, wFamiliar, wSolid, wMastered]
        let unlockPicked = QuizEngine.selectWordsForShieldUnlock(from: all, count: 3)
        #expect(unlockPicked.count == 3)
        #expect(!unlockPicked.contains(where: { $0.id == wNewUnseen.id }))

        // TC25: Khi kho đã học có ít hơn `count` từ, Quiz CHỈ trả các từ đã học hiện có (không lấy New Word)
        let sparseUnlock = QuizEngine.selectWordsForShieldUnlock(from: [wNewUnseen, wFamiliar], count: 2)
        #expect(sparseUnlock.count == 1)
        #expect(sparseUnlock.first?.id == wFamiliar.id)

        // TC26-TC27: Core edit invalidation resets familiarization state cleanly for re-learning
        let oldWord = wFamiliar.word
        let oldMeaning = wFamiliar.vietnameseMeaning
        wFamiliar.word = "articulate"
        wFamiliar.vietnameseMeaning = "diễn đạt rõ ràng"
        wFamiliar.invalidateStagesForCoreContentEdit(oldWord: oldWord, oldMeaning: oldMeaning)
        #expect(wFamiliar.needsFamiliarization == true)
        #expect(wFamiliar.memoryLevel == .newWord)
    }

    // MARK: - V21.0 Scrollingo Rebranding & Cute Visual Vocabulary Learning (TC01-TC26)

    @Test("V21.0 TC01-TC05: Rebranding to Scrollingo preserves Bundle ID, SwiftData, Notifications, and Shield Branding")
    @MainActor
    func testV21_TC01_TC05_ScrollingoBrandingAndSwiftDataPreservation() throws {
        // TC01 & TC04: App display name is Scrollingo while Bundle ID stays com.vocabshield.app
        let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        #expect(displayName == "Scrollingo")
        #expect(Bundle.main.bundleIdentifier == "com.vocabshield.app")

        // TC02: Notification payload includes Scrollingo branding
        let sample = VocabularyWord(
            word: "apple",
            partOfSpeech: "noun",
            ipa: "/ˈæp.əl/",
            vietnameseMeaning: "quả táo",
            exampleSentence: "An apple a day keeps the doctor away."
        )
        let notifPayload = NotificationScheduler.formatPayload(word: sample)
        #expect(notifPayload.title.contains("Scrollingo"))

        // TC03: Shield configuration branding displays Scrollingo
        let shieldSource = ScrollingoShieldConfigurationDataSource()
        let config = shieldSource.buildShieldConfiguration(appName: "TikTok")
        #expect(config.title?.text.contains("Scrollingo") == true)

        // TC05: SwiftData persistence works cleanly across V21 schema fields
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        context.insert(sample)
        try context.save()
        let fetched = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.word == "apple")
    }

    @Test("V21.0 TC06-TC12: VocabularyIllustrationService sense isolation, RAM/Disk cache, custom photo replace, and corrupt-data safety")
    @MainActor
    func testV21_TC06_TC12_IllustrationServiceCacheAndSenseIsolation() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let service = VocabularyIllustrationService.shared

        // TC06: Concrete / Action / Attribute words yield cute pastel sticker images
        let apple = VocabularyWord(word: "apple", partOfSpeech: "noun", ipa: "/ˈæp.əl/", vietnameseMeaning: "quả táo")
        let reliable = VocabularyWord(word: "reliable", partOfSpeech: "adjective", ipa: "/rɪˈlaɪ.ə.bəl/", vietnameseMeaning: "đáng tin cậy")
        context.insert(apple)
        context.insert(reliable)

        // TC07: Abstract/unknown word returns nil safely without crashing or fabricating clipart
        let abstractWord = VocabularyWord(word: "xyloflux99", partOfSpeech: "noun", ipa: "/x/", vietnameseMeaning: "khái niệm trừu tượng")
        context.insert(abstractWord)

        // TC08: Sense isolation — "bank" (ngân hàng) vs "bank" (bờ sông), and "book" (noun) vs "book" (verb)
        let bankFinance = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "/bæŋk/", vietnameseMeaning: "ngân hàng")
        let bankRiver = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "/bæŋk/", vietnameseMeaning: "bờ sông")
        let bookNoun = VocabularyWord(word: "book", partOfSpeech: "noun", ipa: "/bʊk/", vietnameseMeaning: "quyển sách", senseIdentifier: "book.noun.1")
        let bookVerb = VocabularyWord(word: "book", partOfSpeech: "verb", ipa: "/bʊk/", vietnameseMeaning: "đặt chỗ trước", senseIdentifier: "book.verb.1")
        for w in [bankFinance, bankRiver, bookNoun, bookVerb] { context.insert(w) }
        try context.save()

        #expect(bankFinance.effectiveSenseKey != bankRiver.effectiveSenseKey)
        #expect(bookNoun.effectiveSenseKey != bookVerb.effectiveSenseKey)

        #if canImport(UIKit)
        let appleImg = service.illustrationImage(for: apple)
        let reliableImg = service.illustrationImage(for: reliable)
        #expect(appleImg != nil)
        #expect(reliableImg != nil)
        #expect(service.illustrationImage(for: abstractWord) == nil)

        let bankFinanceDesc = service.descriptor(for: bankFinance)
        let bankRiverDesc = service.descriptor(for: bankRiver)
        #expect(bankFinanceDesc.primarySymbol != bankRiverDesc.primarySymbol)
        #expect(service.descriptor(for: bookNoun).primarySymbol != service.descriptor(for: bookVerb).primarySymbol)

        // TC09 & TC10: Cache prevents duplicate re-rendering; disk cache survives RAM clear
        let uniqueAppleKey = "test.cache.apple.\(UUID().uuidString)"
        apple.illustrationSenseKey = uniqueAppleKey
        let firstLoad = service.illustrationImage(for: apple)
        #expect(firstLoad != nil)
        let countAfterFirst = service.renderCountByKey[uniqueAppleKey] ?? 0
        #expect(countAfterFirst == 1)

        // Opening the word repeatedly hits RAM cache -> renderCount stays 1
        let secondLoad = service.illustrationImage(for: apple)
        #expect(secondLoad != nil)
        #expect((service.renderCountByKey[uniqueAppleKey] ?? 0) == 1)

        // Clearing RAM cache still hits Disk Cache -> renderCount stays 1
        service.clearMemoryCacheForTesting()
        let thirdLoad = service.illustrationImage(for: apple)
        #expect(thirdLoad != nil)
        #expect((service.renderCountByKey[uniqueAppleKey] ?? 0) == 1)

        // TC11: User can replace illustration with valid custom image data and reset back
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40))
        let dummyPNG = renderer.pngData { ctx in
            UIColor.systemPink.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        }
        #expect(service.saveCustomIllustrationData(dummyPNG, for: apple) == true)
        #expect(apple.customIllustrationFilename != nil)
        #expect(service.illustrationImage(for: apple) != nil)

        // TC12: Corrupt / invalid image bytes fail safely without crashing or overwriting state
        let prevCustomName = apple.customIllustrationFilename
        let corruptData = Data("not-an-image".utf8)
        #expect(service.saveCustomIllustrationData(corruptData, for: apple) == false)
        #expect(apple.customIllustrationFilename == prevCustomName)

        // Editing core meaning flags illustrationNeedsReview and hides mismatched image until confirmed
        let oldWord = bookNoun.word
        let oldMeaning = bookNoun.vietnameseMeaning
        bookNoun.vietnameseMeaning = "ý nghĩa hoàn toàn mới"
        bookNoun.invalidateStagesForCoreContentEdit(oldWord: oldWord, oldMeaning: oldMeaning)
        #expect(bookNoun.illustrationNeedsReview == true)
        #expect(service.illustrationImage(for: bookNoun) == nil)

        service.resetToDefaultIllustration(for: apple)
        #expect(apple.customIllustrationFilename == nil)
        #endif
    }

    @Test("V21.0 TC13-TC26: Visual Familiarization, Image-Assisted Recall fade-out, Quiz rules, and Shield Unlock")
    @MainActor
    func testV21_TC13_TC26_VisualFamiliarizationAndImageRecallProgression() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let unseenWord = VocabularyWord(word: "apple", partOfSpeech: "noun", ipa: "/ˈæp.əl/", vietnameseMeaning: "quả táo")
        let learnedWord = VocabularyWord(
            word: "house", partOfSpeech: "noun", ipa: "/haʊs/", vietnameseMeaning: "ngôi nhà",
            learningStatusRaw: "reviewing", repetitionLevel: 4, multipleChoicePassed: true, writingPassed: true, speakingPassed: true
        )
        context.insert(unseenWord)
        context.insert(learnedWord)
        try context.save()

        // TC17: Tapping "Tiếp tục" (markFamiliarized) preserves New Word level (does NOT mark Learned/Familiar)
        #expect(unseenWord.needsFamiliarization == true)
        unseenWord.markFamiliarized(at: Date())
        #expect(unseenWord.memoryLevel == .newWord)
        #expect(unseenWord.hasCompletedAllThreeStages == false)

        // TC18-TC20: New word gets visual hints during early MC/Writing; Solid (rep 4) fades out visual hints; Speaking always last
        let queue = QuizEngine.buildThreeStageQueue(for: [unseenWord, learnedWord], allPoolWords: [unseenWord, learnedWord], includeSpeaking: true, seed: 77)
        let appleMC = try #require(queue.first(where: { $0.wordID == unseenWord.id && $0.stage == .multipleChoice }))
        let appleWriting = try #require(queue.first(where: { $0.wordID == unseenWord.id && $0.stage == .writing }))
        let learnedWriting = try #require(queue.first(where: { $0.wordID == learnedWord.id && $0.stage == .writing }))
        #expect(appleMC.showVisualHint == true)
        #expect(appleWriting.showVisualHint == true)
        #expect(learnedWriting.showVisualHint == false)

        let speakingIndices = queue.enumerated().compactMap { $0.element.stage == .speaking ? $0.offset : nil }
        let nonSpeakingIndices = queue.enumerated().compactMap { $0.element.stage != .speaking ? $0.offset : nil }
        #expect(try #require(nonSpeakingIndices.max()) < #require(speakingIndices.min()))

        // TC23-TC26: Shield Unlock chỉ trả từ đã học (không lấy unseenWord dù bật illustration)
        unseenWord.isIllustrationDisabled = true
        let shieldWords = QuizEngine.selectWordsForShieldUnlock(from: [unseenWord, learnedWord], count: 2)
        #expect(shieldWords.count == 1)
        #expect(shieldWords.first?.id == learnedWord.id)
    }

    // MARK: - V24.1 & V24.2 Complete ForumFlash Vocabulary Library Integration Tests (TC01-TC27)

    @Test("V24.1 TC01-TC08: Scan all 25 ForumFlash CSV files from Data/, verify RFC-4180 parsing, Unicode, Pattern, Examples, and error reporting")
    @MainActor
    func testV24_TC01_TC08_ScanAll25ForumFlashCSVFilesAndParserValidation() throws {
        let discovery = ForumFlashImporter.discoverSpecs()
        #expect(discovery.discoveredFilenames.count == 25)
        #expect(discovery.missingOfficialFiles.isEmpty)
        #expect(ForumFlashImporter.officialSpecs.count == 25)

        var totalRows = 0
        var allTerms = Set<String>()
        for spec in ForumFlashImporter.officialSpecs {
            let content = try #require(ForumFlashImporter.loadCSVContent(for: spec.filename), "Missing CSV: \(spec.filename)")
            let parsed = ForumFlashImporter.parseCSV(content: content, filename: spec.filename)
            #expect(parsed.errors.isEmpty, "Unexpected parse errors in \(spec.filename): \(parsed.errors)")
            #expect(parsed.rows.count == 200, "Expected 200 rows in \(spec.filename), got \(parsed.rows.count)")
            #expect(parsed.rows.allSatisfy { $0.topic == spec.originalTopic })
            totalRows += parsed.rows.count
            for row in parsed.rows {
                allTerms.insert(row.term.lowercased())
                #expect(!row.pattern.isEmpty)
                #expect(!row.examples.isEmpty)
            }
        }
        #expect(totalRows == 5000)
        #expect(allTerms.count == 5000)

        // Check specific multi-word ForumFlash row preserves Vietnamese Unicode, Pattern with '/', and '|' examples
        let techContent = try #require(ForumFlashImporter.loadCSVContent(for: "forumflash-technology-digital-life.csv"))
        let techParsed = ForumFlashImporter.parseCSV(content: techContent, filename: "forumflash-technology-digital-life.csv")
        let aiRow = try #require(techParsed.rows.first(where: { $0.term == "artificial intelligence" }))
        #expect(aiRow.definition == "trí tuệ nhân tạo")
        #expect(aiRow.partOfSpeech == "Cụm danh từ")
        #expect(aiRow.pattern == "danh từ không đếm được, viết tắt AI; train/deploy + artificial intelligence")
        #expect(aiRow.examples.count >= 2)
        #expect(aiRow.topic == "Technology & Digital Life")

        // TC05-TC08: RFC-4180 BOM, quotes with commas & newlines, bad header & bad row reporting (never silent)
        let bomAndQuotedCSV = "\u{FEFF}Term,Definition,Part of speech,Pattern,Examples,Topic\n\"policy, urban\",\"chính sách\nđô thị\",Cụm danh từ,adopt/enforce policy,\"First, sentence.|Second sentence.\",Cities & Urban Life\nbad_only_two_cols,only_two\n,missing term,Danh từ,p,ex,Cities & Urban Life\n"
        let customParsed = ForumFlashImporter.parseCSV(content: bomAndQuotedCSV, filename: "test.csv")
        #expect(customParsed.rows.count == 1)
        #expect(customParsed.rows[0].term == "policy, urban")
        #expect(customParsed.rows[0].definition == "chính sách\nđô thị")
        #expect(customParsed.rows[0].examples == ["First, sentence.", "Second sentence."])
        #expect(customParsed.errors.count == 2)

        let badHeaderCSV = "Word,Meaning\ncat,mèo\n"
        let badHeaderResult = ForumFlashImporter.parseCSV(content: badHeaderCSV, filename: "bad-header.csv")
        #expect(badHeaderResult.rows.isEmpty)
        #expect(badHeaderResult.errors.count == 1)
        #expect(badHeaderResult.errors[0].contains("Sai định dạng header CSV"))

        // Extra file outside the 25 official files is also discovered when present in directory
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ff-extra-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let extraURL = tempDir.appendingPathComponent("forumflash-custom-extra.csv")
        let extraCSV = "Term,Definition,Part of speech,Pattern,Examples,Topic\nresilience,khả năng phục hồi,Danh từ,build resilience,Cities build resilience.|Resilience matters.,Custom Extra\n"
        try extraCSV.write(to: extraURL, atomically: true, encoding: .utf8)
        let extraDiscovery = ForumFlashImporter.discoverSpecs(in: tempDir)
        #expect(extraDiscovery.extraFilenames == ["forumflash-custom-extra.csv"])
        #expect(extraDiscovery.specs.contains(where: { $0.filename == "forumflash-custom-extra.csv" && $0.originalTopic == "Custom Extra" }))
    }

    @Test("V24.1 TC09-TC15: Idempotent import creates 25 collections with 5000 real words, protects User Overrides & SRS progress, and survives missing source files")
    @MainActor
    func testV24_TC09_TC15_IdempotentImport25CollectionsUserOverridesProgressAndMissingFileSafety() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()

        // Personal user word with identical spelling must NOT be merged or overwritten
        let personalAI = VocabularyWord(
            word: "artificial intelligence",
            partOfSpeech: "noun",
            ipa: "/ˌɑː.tɪˈfɪʃ.əl ɪnˈtel.ɪ.dʒəns/",
            vietnameseMeaning: "Nghĩa cá nhân tự thêm"
        )
        context.insert(personalAI)
        try context.save()

        let report1 = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report1.filesDiscoveredCount == 25)
        #expect(report1.filesProcessed == 25)
        #expect(report1.validFilesCount == 25)
        #expect(report1.invalidFilesCount == 0)
        #expect(report1.validRowsCount == 5000)
        #expect(report1.insertedWordsCount == 5000)
        #expect(report1.collectionsCreatedCount == 25)
        #expect(report1.errors.isEmpty)

        let allTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let ffTopics = allTopics.filter { $0.isForumFlashCollection }
        #expect(ffTopics.count == 25)
        #expect(ffTopics.allSatisfy { $0.isBuiltIn && !$0.isAddedToLibrary && !$0.isEnabledForStudy && $0.words.count == 200 })

        let allWords = try context.fetch(FetchDescriptor<VocabularyWord>())
        let ffWords = allWords.filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(ffWords.count == 5000)
        #expect(personalAI.vietnameseMeaning == "Nghĩa cá nhân tự thêm")
        #expect(personalAI.sourceID == nil)

        // Simulate User Override on 1 ForumFlash word + LearningProgress on another
        let customizedWord = try #require(ffWords.first(where: { $0.word == "artificial intelligence" }))
        customizedWord.vietnameseMeaning = "Trí tuệ nhân tạo (đã tự sửa)"
        customizedWord.usagePattern = "custom AI pattern"
        customizedWord.isUserCustomized = true

        let studiedWord = try #require(ffWords.first(where: { $0.word == "public health" }))
        _ = srs.applyStageAttempt(to: studiedWord, stage: .multipleChoice, isCorrect: true, userResponse: studiedWord.vietnameseMeaning)
        _ = srs.applyStageAttempt(to: studiedWord, stage: .writing, isCorrect: true, userResponse: studiedWord.word)
        _ = srs.applyStageAttempt(to: studiedWord, stage: .speaking, isCorrect: true, userResponse: studiedWord.word)
        #expect(studiedWord.memoryLevel == .familiar)
        let savedReviewCount = studiedWord.reviewRecords.count
        #expect(savedReviewCount == 3)
        try context.save()

        // Second import (idempotency + protection of User Overrides & SRS progress)
        let report2 = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report2.collectionsCreatedCount == 0)
        #expect(report2.collectionsUpdatedCount == 25)
        #expect(report2.insertedWordsCount == 0)
        #expect(report2.existingWordsPreservedCount == 5000)

        let ffWordsAfter = try context.fetch(FetchDescriptor<VocabularyWord>()).filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(ffWordsAfter.count == 5000)
        #expect(customizedWord.vietnameseMeaning == "Trí tuệ nhân tạo (đã tự sửa)")
        #expect(customizedWord.usagePattern == "custom AI pattern")
        #expect(studiedWord.memoryLevel == .familiar)
        #expect(studiedWord.reviewRecords.count == savedReviewCount)

        // TC14: Missing source files must NOT delete previously imported collections or words
        let emptyDir = FileManager.default.temporaryDirectory.appendingPathComponent("ff-empty-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: emptyDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: emptyDir) }

        let missingReport = ForumFlashImporter.importAllBundledCSVFiles(context: context, customDirectory: emptyDir)
        #expect(missingReport.missingFiles.count == 25)
        #expect(!missingReport.errors.isEmpty)
        let ffTopicsAfterMissing = try context.fetch(FetchDescriptor<VocabularyTopic>()).filter { $0.isForumFlashCollection }
        #expect(ffTopicsAfterMissing.count == 25)
        let ffWordsAfterMissing = try context.fetch(FetchDescriptor<VocabularyWord>()).filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(ffWordsAfterMissing.count == 5000)
    }

    @Test("V24.1 TC16-TC27: Add/toggle Built-in Collection, 8-word session batching, multi-word phrase quiz, and Shield Quiz excludes New Words")
    @MainActor
    func testV24_TC16_TC27_CollectionLibraryAddToggleSessionBatchingMultiWordAndShieldQuiz() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()

        _ = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        let allTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let eduCol = try #require(allTopics.first(where: { $0.originalTopicName == "Education & Learning" }))
        let techCol = try #require(allTopics.first(where: { $0.originalTopicName == "Technology & Digital Life" }))

        #expect(eduCol.displayTitle == "Giáo dục & Học tập")
        #expect(eduCol.totalWordsCount == 200)
        #expect(eduCol.isAddedToLibrary == false)

        // Add Collection to library & toggle study eligibility
        eduCol.isAddedToLibrary = true
        eduCol.isEnabledForStudy = true
        techCol.isAddedToLibrary = true
        techCol.isEnabledForStudy = true
        try context.save()

        let aiWord = try #require(techCol.words.first(where: { $0.word == "artificial intelligence" }))
        #expect(aiWord.displayPartOfSpeech == "Cụm danh từ")
        #expect(aiWord.effectiveUsagePattern == "danh từ không đếm được, viết tắt AI; train/deploy + artificial intelligence")
        #expect(aiWord.isEligibleForActiveStudy == true)
        #expect(aiWord.memoryLevel == .newWord)

        techCol.isEnabledForStudy = false
        #expect(aiWord.isEligibleForActiveStudy == false)
        techCol.isEnabledForStudy = true

        // TC22: Collection Study Session batches 200 words into a 8-word session, Familiarization keeps New Word
        let batch = QuizEngine.selectWordsForCollectionSession(collectionWords: techCol.words, maxSessionSize: 8)
        #expect(batch.count == 8)
        #expect(aiWord.needsFamiliarization == true)
        aiWord.markFamiliarized()
        #expect(aiWord.needsFamiliarization == false)
        #expect(aiWord.memoryLevel == .newWord) // Never promotes New Word -> Familiar prematurely

        // Multi-word phrase Writing & Speaking checks (TC23-TC26)
        #expect(QuizEngine.evaluate(userAnswer: "artificial intelligence", targetWord: aiWord.word) == .correctFirstTry)
        #expect(QuizEngine.evaluate(userAnswer: "artificial", targetWord: aiWord.word) == .incorrect)
        #expect(QuizEngine.evaluateSpeakingTranscript(transcript: "Many hospitals deploy artificial intelligence today.", targetWord: aiWord.word) == true)
        #expect(QuizEngine.evaluateSpeakingTranscript(transcript: "intelligence", targetWord: aiWord.word) == false)

        let queue = QuizEngine.buildThreeStageQueue(for: Array(batch.prefix(3)), allPoolWords: techCol.words, includeSpeaking: true, seed: 24)
        let speakingIdx = queue.enumerated().compactMap { $0.element.stage == .speaking ? $0.offset : nil }
        let nonSpeakingIdx = queue.enumerated().compactMap { $0.element.stage != .speaking ? $0.offset : nil }
        #expect(try #require(nonSpeakingIdx.max()) < #require(speakingIdx.min()))

        // Complete 3 stages on 3 Education words so they become Familiar/Solid/Mastered
        let learnedSamples = Array(eduCol.words.prefix(3))
        let day0 = Date(timeIntervalSince1970: 1_700_000_000)
        for (idx, w) in learnedSamples.enumerated() {
            w.markFamiliarized(at: day0)
            let s1 = UUID()
            _ = srs.applyStageAttempt(to: w, stage: .multipleChoice, isCorrect: true, at: day0, sessionID: s1)
            _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: day0, sessionID: s1)
            _ = srs.applyStageAttempt(to: w, stage: .speaking, isCorrect: true, at: day0, sessionID: s1)
            if idx >= 1 {
                _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: day0.addingTimeInterval(86400), sessionID: UUID())
            }
            if idx == 2 {
                _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: day0.addingTimeInterval(86400 * 4), sessionID: UUID())
                _ = srs.applyLearningAttempt(to: w, exerciseKind: .recallCloze, result: .correctFirstTry, at: day0.addingTimeInterval(86400 * 11), sessionID: UUID(), contextFingerprint: "ctx-2")
            }
        }
        #expect(learnedSamples[0].memoryLevel == .familiar)
        #expect(learnedSamples[1].memoryLevel == .solid)
        #expect(learnedSamples[2].memoryLevel == .mastered)

        // TC27: Shield Quiz MUST only pick learned words (Familiar/Solid/Mastered) and NEVER pick New Words
        let allWords = try context.fetch(FetchDescriptor<VocabularyWord>())
        let shieldPick = QuizEngine.selectWordsForShieldUnlock(from: allWords, count: 3, now: day0.addingTimeInterval(86400 * 100))
        #expect(shieldPick.count == 3)
        #expect(shieldPick.allSatisfy { $0.memoryLevel != .newWord })
        let pickedIDs = Set(shieldPick.map(\.id))
        #expect(pickedIDs == Set(learnedSamples.map(\.id)))
    }

    // MARK: - V25.0 Performance, Safe Collection Delete/Remove, & Settings Statistics Tests

    @Test("V25.0 TC01-TC10: Fast manifest check, cached Collection summaries, 40-word pagination, duplicate audit & image downsampling")
    @MainActor
    func testV25_TC01_TC10_PerformanceFastManifestCachedSummaryPaginationAndDuplicateAudit() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.filesProcessed == 25)
        #expect(report.insertedWordsCount == 5_000)

        let topics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let ffTopics = topics.filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(ffTopics.count == 25)

        // Cached summary counts populated on all 25 ForumFlash collections without faulting words
        for col in ffTopics {
            #expect(col.cachedTotalWordsCount == 200)
            #expect(col.cachedNewWordsCount == 200)
            #expect(col.cachedLearnedWordsCount == 0)
            #expect(col.summaryUpdatedAt != nil)
            #expect(col.fastTotalWordsCount == 200)
            #expect(col.fastLearnedWordsCount == 0)
            #expect(col.fastWordCount(for: .newWord) == 200)
            #expect(col.fastProgressFraction == 0.0)
        }

        // Benchmark warm manifest readiness check across 25 collections
        let discovery = ForumFlashImporter.discoverSpecs()
        let clock = ContinuousClock()
        let manifestElapsed = clock.measure {
            let ready = ForumFlashImporter.checkTopicsReady(
                existingTopics: topics,
                expectedFilenames: discovery.discoveredFilenames
            )
            #expect(ready == true)
        }
        print("[V25 BENCHMARK] Warm manifest check across 25 ForumFlash topics: \(manifestElapsed)")

        // Collection Detail Pagination (40 per batch, stable, zero duplicates/drops)
        let firstCollection = try #require(ffTopics.first)
        let sorted = firstCollection.words.sorted {
            let cmp = $0.word.localizedCaseInsensitiveCompare($1.word)
            return cmp != .orderedSame ? cmp == .orderedAscending : $0.id.uuidString < $1.id.uuidString
        }
        let page1 = CollectionDetailView.paginatedSlice(from: sorted, page: 1, pageSize: 40)
        let page5 = CollectionDetailView.paginatedSlice(from: sorted, page: 5, pageSize: 40)
        #expect(page1.count == 40)
        #expect(page5.count == 200)
        #expect(Set(page5.map(\.id)).count == 200)

        // Duplicate audit safely removes uncustomized duplicate rows while protecting practiced/customized rows
        let targetWord = try #require(firstCollection.words.first)
        let targetSID = try #require(targetWord.sourceID)
        targetWord.isUserCustomized = true
        targetWord.repetitionLevel = 4
        targetWord.learningStatusRaw = "reviewing"
        targetWord.multipleChoicePassed = true
        targetWord.writingPassed = true
        targetWord.speakingPassed = true

        let uncustomizedDup = VocabularyWord(
            word: targetWord.word,
            partOfSpeech: targetWord.partOfSpeech,
            ipa: "",
            vietnameseMeaning: targetWord.vietnameseMeaning,
            sourceID: targetSID,
            sourceName: ForumFlashImporter.sourceName,
            isUserCustomized: false
        )
        context.insert(uncustomizedDup)

        let protectedPracticedDup = VocabularyWord(
            word: targetWord.word,
            partOfSpeech: targetWord.partOfSpeech,
            ipa: "",
            vietnameseMeaning: "Nghĩa người dùng tự sửa",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            sourceID: targetSID,
            sourceName: ForumFlashImporter.sourceName,
            isUserCustomized: true
        )
        context.insert(protectedPracticedDup)
        try context.save()

        let audit = ForumFlashImporter.auditAndCleanSafeDuplicates(context: context)
        #expect(audit.duplicateWordsMergedCount == 1)
        #expect(audit.protectedCustomizedOrPracticedSkippedCount == 1)
        #expect(Set(firstCollection.words.map(\.id)).count == firstCollection.words.count)

        let remainingWords = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(remainingWords.contains(where: { $0.id == uncustomizedDup.id }) == false)
        #expect(remainingWords.contains(where: { $0.id == targetWord.id }) == true)
        #expect(remainingWords.contains(where: { $0.id == protectedPracticedDup.id }) == true)

        #if canImport(UIKit)
        // Custom illustration ImageIO downsampling caps oversized images at <= 640px & clears disk cache safely
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1400, height: 1050))
        let largeImg = renderer.image { ctx in
            UIColor.systemOrange.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1400, height: 1050))
        }
        let pngData = try #require(largeImg.pngData())
        let savedImg = VocabularyIllustrationService.shared.saveCustomIllustrationData(pngData, for: targetWord)
        #expect(savedImg == true)
        if let loaded = VocabularyIllustrationService.shared.illustrationImage(for: targetWord) {
            #expect(max(loaded.size.width, loaded.size.height) <= 640.5)
        }
        VocabularyIllustrationService.shared.resetToDefaultIllustration(for: targetWord)
        VocabularyIllustrationService.shared.clearGeneratedIllustrationCache()
        #expect(VocabularyIllustrationService.shared.diskCacheSizeBytes() == 0)
        #endif
    }

    @Test("V25.0 TC11-TC20: Built-in collection remove preserves SRS progress & user collection delete never deletes words")
    @MainActor
    func testV25_TC11_TC20_CollectionRemoveBuiltInAndSafeDeleteUserCollection() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let eduSpec = try #require(ForumFlashImporter.officialSpecs.first { $0.id == "education-learning" })

        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.insertedWordsCount == 5_000)

        let topics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let eduCol = try #require(topics.first { $0.collectionStableID == eduSpec.stableCollectionID })
        CollectionManagementService.addBuiltInCollectionToLibrary(eduCol, context: context)
        #expect(eduCol.isAddedToLibrary == true)
        #expect(eduCol.isEnabledForStudy == true)

        // Complete 3 stages on 2 words so they reach Familiar and generate ReviewRecords
        let now = Date(timeIntervalSince1970: 1_763_280_000)
        let sampleWords = Array(eduCol.words.prefix(2))
        for w in sampleWords {
            w.markFamiliarized(at: now)
            let sid = UUID()
            _ = srs.applyStageAttempt(to: w, stage: .multipleChoice, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .speaking, isCorrect: true, at: now, sessionID: sid)
        }
        try context.save()
        #expect(eduCol.fastLearnedWordsCount == 2)
        let reviewCountBeforeRemove = (try context.fetch(FetchDescriptor<ReviewRecord>())).count
        #expect(reviewCountBeforeRemove >= 6)

        // Built-in remove: unlinks from Home Library while preserving words, ReviewRecord & SRS progress
        CollectionManagementService.removeBuiltInCollectionFromLibrary(eduCol, context: context, now: now)
        #expect(eduCol.isAddedToLibrary == false)
        #expect(eduCol.isEnabledForStudy == false)
        #expect(eduCol.words.count == 200)
        for w in sampleWords {
            #expect(w.memoryLevel == WordMemoryLevel.familiar)
            #expect(w.hasCompletedAllThreeStages == true)
        }
        #expect((try context.fetch(FetchDescriptor<ReviewRecord>())).count == reviewCountBeforeRemove)

        // Deleting a built-in collection hard-delete attempt MUST be refused
        let refusedBuiltInDelete = CollectionManagementService.deleteUserCreatedCollection(eduCol, context: context)
        #expect(refusedBuiltInDelete.didDeleteCollection == false)

        // Re-adding Built-in collection restores exact learned progress
        CollectionManagementService.addBuiltInCollectionToLibrary(eduCol, context: context, now: now)
        #expect(eduCol.isAddedToLibrary == true)
        #expect(eduCol.fastLearnedWordsCount == 2)

        // User-created collection delete: deletes ONLY the collection, never shared words or solo user words
        let userA = VocabularyTopic(name: "User Collection A", isDefault: false, isEnabled: true, isInMyLibrary: true, sourceTypeRaw: CollectionSourceType.userCreated.rawValue)
        let userB = VocabularyTopic(name: "User Collection B", isDefault: false, isEnabled: true, isInMyLibrary: true, sourceTypeRaw: CollectionSourceType.userCreated.rawValue)
        context.insert(userA)
        context.insert(userB)

        let sharedWord = VocabularyWord(
            word: "synergy",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "sức mạnh cộng hưởng",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            learnedAt: now,
            topics: [userA, userB]
        )
        let soloUserWord = VocabularyWord(
            word: "ephemeral",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "phù du, ngắn ngủi",
            learningStatusRaw: "learning",
            repetitionLevel: 1,
            multipleChoicePassed: true,
            topics: [userA]
        )
        context.insert(sharedWord)
        context.insert(soloUserWord)
        userA.recalculateCachedSummary(now: now)
        userB.recalculateCachedSummary(now: now)
        try context.save()

        let deleteOutcome = CollectionManagementService.deleteUserCreatedCollection(userA, context: context, now: now)
        #expect(deleteOutcome.didDeleteCollection == true)
        #expect(deleteOutcome.unlinkedWordsCount == 2)
        #expect(deleteOutcome.retainedWordsCount == 2)

        let allTopicsAfter = try context.fetch(FetchDescriptor<VocabularyTopic>())
        #expect(allTopicsAfter.contains(where: { $0.id == userA.id }) == false)
        #expect(allTopicsAfter.contains(where: { $0.id == userB.id }) == true)
        #expect(userB.words.contains(where: { $0.id == sharedWord.id }) == true)
        #expect(userB.fastTotalWordsCount == 1)

        let allWordsAfter = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(allWordsAfter.contains(where: { $0.id == sharedWord.id }) == true)
        #expect(allWordsAfter.contains(where: { $0.id == soloUserWord.id }) == true)
        #expect(soloUserWord.topics.isEmpty == true)
        #expect(sharedWord.memoryLevel == WordMemoryLevel.familiar)
    }

    @Test("V25.0 TC21-TC38: Deduplicated library stats, real T2..CN weekly activity, and Shield Quiz targeted fetch")
    @MainActor
    func testV25_TC21_TC38_SettingsStatisticsWeeklyActivityAndShieldQuizRegression() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .current
        cal.firstWeekday = 2

        // Fixed Wednesday inside week (Mon=Nov 16, Tue=Nov 17, Wed=Nov 18, 2026)
        let monday = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 9))!
        let wednesday = cal.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 10))!

        let col1 = VocabularyTopic(name: "Collection 1", isDefault: false, isEnabled: true, isInMyLibrary: true, sourceTypeRaw: CollectionSourceType.userCreated.rawValue)
        let col2 = VocabularyTopic(name: "Collection 2", isDefault: false, isEnabled: true, isInMyLibrary: true, sourceTypeRaw: CollectionSourceType.userCreated.rawValue)
        let exploreCol = VocabularyTopic(name: "Explore Hidden", isDefault: true, isEnabled: false, isInMyLibrary: false, sourceTypeRaw: CollectionSourceType.builtIn.rawValue)
        context.insert(col1)
        context.insert(col2)
        context.insert(exploreCol)

        // Word shared across col1 and col2 (must NOT be double-counted!)
        let sharedFamiliar = VocabularyWord(
            word: "resilient",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "kiên cường",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            learnedAt: monday,
            nextReviewAt: wednesday.addingTimeInterval(3600),
            topics: [col1, col2]
        )
        let masteredWed = VocabularyWord(
            word: "mitigate",
            partOfSpeech: "verb",
            ipa: "",
            vietnameseMeaning: "giảm thiểu",
            learningStatusRaw: "mastered",
            repetitionLevel: 5,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            learnedAt: wednesday,
            nextReviewAt: wednesday.addingTimeInterval(-3600),
            topics: [col1]
        )
        let solidWed = VocabularyWord(
            word: "sustainable",
            partOfSpeech: "adjective",
            ipa: "",
            vietnameseMeaning: "bền vững",
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            learnedAt: wednesday,
            nextReviewAt: wednesday.addingTimeInterval(-600),
            topics: [col2]
        )
        let newLibWord = VocabularyWord(
            word: "novice",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "người mới",
            learningStatusRaw: "new",
            topics: [col1]
        )
        let unaddedExploreWord = VocabularyWord(
            word: "unseen_catalog_only",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "chưa thêm",
            learningStatusRaw: "new",
            topics: [exploreCol]
        )
        context.insert(sharedFamiliar)
        context.insert(masteredWed)
        context.insert(solidWed)
        context.insert(newLibWord)
        context.insert(unaddedExploreWord)

        // Streak records for Mon, Tue, Wed -> streak == 3
        let tuesday = cal.date(byAdding: .day, value: 1, to: monday)!
        context.insert(ReviewRecord(reviewedAt: monday, resultTypeRaw: "correctFirstTry", word: sharedFamiliar))
        context.insert(ReviewRecord(reviewedAt: tuesday, resultTypeRaw: "correctFirstTry", word: sharedFamiliar))
        context.insert(ReviewRecord(reviewedAt: wednesday, resultTypeRaw: "correctFirstTry", word: masteredWed))
        try context.save()

        let snapshot = VocabularyStatisticsService.computeSnapshot(context: context, now: wednesday, calendar: cal)
        #expect(snapshot.totalUniqueWords == 5)
        #expect(snapshot.libraryWordsCount == 4) // excludes unpracticed explore-only word
        #expect(snapshot.familiarCount == 1)     // not double-counted despite being in col1 + col2
        #expect(snapshot.solidCount == 1)
        #expect(snapshot.masteredCount == 1)
        #expect(snapshot.newCount == 1)
        #expect(snapshot.learnedTotalCount == 3)
        #expect(snapshot.currentStreakDays == 3)

        // Real weekly activity T2..CN with zeros on unstudied days (Thu..Sun)
        #expect(snapshot.weeklyActivity.count == 7)
        #expect(snapshot.weeklyActivity.map(\.weekdayLabel) == ["T2", "T3", "T4", "T5", "T6", "T7", "CN"])
        #expect(snapshot.weeklyActivity[0].wordsLearnedCount == 1) // T2: sharedFamiliar
        #expect(snapshot.weeklyActivity[1].wordsLearnedCount == 0) // T3: 0 learned
        #expect(snapshot.weeklyActivity[2].wordsLearnedCount == 2) // T4 (Wed): mastered + solid
        #expect(snapshot.weeklyActivity[3].wordsLearnedCount == 0)
        #expect(snapshot.weeklyActivity[6].wordsLearnedCount == 0)

        // Targeted Shield Quiz fetch returns only learned words (Familiar/Solid/Mastered)
        let shieldWords = QuizEngine.fetchWordsForShieldUnlock(context: context, count: 3, now: wednesday)
        #expect(shieldWords.count == 3)
        #expect(shieldWords.allSatisfy { $0.memoryLevel != WordMemoryLevel.newWord })
        #expect(shieldWords.contains(where: { $0.id == newLibWord.id }) == false)
        #expect(shieldWords.contains(where: { $0.id == unaddedExploreWord.id }) == false)
    }

    // MARK: - V26.2 Optimized Cute Illustrations, Offline Collection Stickers & Drag-Drop Reorder Tests (TC01-TC30)

    @Test("V26.2 TC01-TC07: All 25 ForumFlash sticker assets exist, user collection fallback works, and drag-drop sortOrder persists across re-imports")
    @MainActor
    func testV26_TC01_TC07_CollectionStickerAssetsFallbackAndDragDropSortPersistence() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.filesProcessed == 25)
        #expect(report.insertedWordsCount == 5_000)

        let allTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let ffTopics = allTopics.filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(ffTopics.count == 25)

        // TC01 & TC02: Every single official ForumFlash collection maps to its real bundled sticker asset
        for spec in ForumFlashImporter.officialSpecs {
            let topic = try #require(ffTopics.first { $0.collectionStableID == spec.stableCollectionID })
            let expectedAsset = "collection_sticker_\(spec.id)"
            #expect(topic.illustrationAssetName == expectedAsset)
            #expect(topic.resolvedIllustrationAssetName == expectedAsset)
            #if canImport(UIKit)
            #expect(UIImage(named: expectedAsset) != nil, "Missing UIImage asset \(expectedAsset)")
            #endif
        }

        // TC03: User-created collection without custom asset falls back cleanly (`resolvedIllustrationAssetName == nil`)
        let userCustom = VocabularyTopic(
            name: "Ghi chú riêng",
            iconName: "star.circle.fill",
            colorHex: "0EA5E9",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.userCreated.rawValue
        )
        context.insert(userCustom)
        try context.save()
        #expect(userCustom.resolvedIllustrationAssetName == nil)

        // TC04-TC06: Drag-drop reordering persists sortOrder across re-import & add/remove
        let col1 = try #require(ffTopics.first { $0.sourceFile == "forumflash-cities-urban-life.csv" })
        let col2 = try #require(ffTopics.first { $0.sourceFile == "forumflash-education-learning.csv" })
        let col3 = try #require(ffTopics.first { $0.sourceFile == "forumflash-technology-digital-life.csv" })
        let col4 = try #require(ffTopics.first { $0.sourceFile == "forumflash-health-well-being.csv" })

        CollectionManagementService.addBuiltInCollectionToLibrary(col1, context: context)
        CollectionManagementService.addBuiltInCollectionToLibrary(col2, context: context)
        CollectionManagementService.addBuiltInCollectionToLibrary(col3, context: context)

        let baseOrderBeforeDrag = [col1, col2, col3]
        let reordered = CollectionManagementService.reorderCollection(
            draggedID: col3.id,
            targetID: col1.id,
            in: baseOrderBeforeDrag,
            context: context
        )
        #expect(reordered.map(\.id) == [col3.id, col1.id, col2.id])
        #expect(col3.sortOrder == 0)
        #expect(col1.sortOrder == 1)
        #expect(col2.sortOrder == 2)

        // Re-running ForumFlashImporter MUST preserve personal sortOrder & library state
        let reimport = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(reimport.collectionsUpdatedCount == 25)
        #expect(col3.sortOrder == 0)
        #expect(col1.sortOrder == 1)
        #expect(col2.sortOrder == 2)
        #expect(col3.isAddedToLibrary == true)

        // Removing col1 & adding col4 preserves col3 < col2 order and appends col4 after them
        CollectionManagementService.removeBuiltInCollectionFromLibrary(col1, context: context)
        CollectionManagementService.addBuiltInCollectionToLibrary(col4, context: context)
        #expect((col3.sortOrder ?? 999) < (col2.sortOrder ?? -1))
        #expect((col4.sortOrder ?? -1) > (col2.sortOrder ?? 999))

        // Accessibility step move swaps col3 and col2 cleanly
        CollectionManagementService.stepMoveCollection(col2, offset: -1, in: [col3, col2], context: context)
        #expect(col2.sortOrder == 0)
        #expect(col3.sortOrder == 1)
    }

    @Test("V26.2 TC08-TC15: On-demand word illustration cache, async request deduplication, sense isolation, abstract safety & disk cache eviction")
    @MainActor
    func testV26_TC08_TC15_WordIllustrationCacheAsyncDeduplicationSenseIsolationAndDiskLimit() async throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("v26-cache-\(UUID().uuidString)", isDirectory: true)
        let tempDisk = tempRoot.appendingPathComponent("Disk", isDirectory: true)
        let tempCustom = tempRoot.appendingPathComponent("Custom", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let isolatedCache = VocabularyIllustrationCache(
            memoryLimitBytes: 12 * 1024 * 1024,
            maxDiskCacheBytes: 256 * 1024,
            diskDirectory: tempDisk,
            customDirectory: tempCustom
        )
        let service = VocabularyIllustrationService(cache: isolatedCache)

        #if canImport(UIKit)
        // TC11: Bulk import of 5,000 ForumFlash words creates ZERO cached word images on startup/import
        let importReport = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(importReport.insertedWordsCount == 5_000)
        #expect(service.diskCacheSizeBytes() == 0)
        #expect(service.renderCountByKey.isEmpty)

        // TC08-TC10: Concurrent async loads for same WordSense are deduplicated and rendered exactly once
        let appleWord = VocabularyWord(
            word: "apple",
            partOfSpeech: "noun",
            ipa: "/ˈæp.əl/",
            vietnameseMeaning: "quả táo",
            senseIdentifier: "apple.v26.test"
        )
        context.insert(appleWord)
        try context.save()

        async let firstFetch = service.loadIllustrationAsync(for: appleWord)
        async let secondFetch = service.loadIllustrationAsync(for: appleWord)
        let (img1, img2) = await (firstFetch, secondFetch)
        #expect(img1 != nil)
        #expect(img2 != nil)
        #expect((service.renderCountByKey[appleWord.effectiveSenseKey] ?? 0) == 1)
        #expect(service.deduplicatedRequestCount >= 1)

        // Subsequent RAM cache hit never re-renders
        let thirdFetch = await service.loadIllustrationAsync(for: appleWord)
        #expect(thirdFetch != nil)
        #expect((service.renderCountByKey[appleWord.effectiveSenseKey] ?? 0) == 1)
        #expect(service.cacheHitCount >= 1)

        // TC12: Sense disambiguation isolates bank, book, plant, fine
        let plantBotany = VocabularyWord(word: "plant", partOfSpeech: "noun", ipa: "/plænt/", vietnameseMeaning: "cây trồng", senseIdentifier: "plant.noun.botany")
        let plantFactory = VocabularyWord(word: "plant", partOfSpeech: "noun", ipa: "/plænt/", vietnameseMeaning: "nhà máy sản xuất", senseIdentifier: "plant.noun.factory")
        let fineGood = VocabularyWord(word: "fine", partOfSpeech: "adjective", ipa: "/faɪn/", vietnameseMeaning: "tốt đẹp")
        let finePenalty = VocabularyWord(word: "fine", partOfSpeech: "noun", ipa: "/faɪn/", vietnameseMeaning: "tiền phạt", senseIdentifier: "fine.noun.penalty")
        #expect(service.descriptor(for: plantBotany).primarySymbol != service.descriptor(for: plantFactory).primarySymbol)
        #expect(service.descriptor(for: fineGood).primarySymbol != service.descriptor(for: finePenalty).primarySymbol)

        // TC13: Abstract word has no fabricated image yet remains fully studyable
        let abstractWord = VocabularyWord(word: "epistemology", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "nhận thức luận")
        #expect(service.shouldShowIllustrationCard(for: abstractWord) == false)
        let abstractImg = await service.loadIllustrationAsync(for: abstractWord)
        #expect(abstractImg == nil)
        abstractWord.markFamiliarized()
        #expect(abstractWord.needsFamiliarization == false)

        // TC14 & TC15: Enforce disk cache limit removes generated PNGs while preserving user custom photos 100%
        let customWord = VocabularyWord(word: "myoffice", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "văn phòng của tôi")
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200))
        let customPNG = try #require(renderer.image { ctx in
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
        }.pngData())
        #expect(service.saveCustomIllustrationData(customPNG, for: customWord) == true)
        let customFilename = try #require(customWord.customIllustrationFilename)
        let customURL = tempCustom.appendingPathComponent(customFilename)
        #expect(FileManager.default.fileExists(atPath: customURL.path) == true)

        _ = await service.loadIllustrationAsync(for: plantBotany)
        _ = await service.loadIllustrationAsync(for: plantFactory)
        #expect(service.diskCacheSizeBytes() > 1_000)

        let evictedCount = service.enforceDiskCacheLimit(maxBytes: 500)
        #expect(evictedCount >= 1)
        #expect(service.diskCacheSizeBytes() <= 500)
        #expect(FileManager.default.fileExists(atPath: customURL.path) == true)
        #expect(service.illustrationImage(for: customWord) != nil)
        #endif
    }

    @Test("V26.2 TC16-TC30: Collection & Word performance benchmarks plus Quiz/SRS/Shield regression checks")
    @MainActor
    func testV26_TC16_TC30_PerformanceBenchmarksAndFullRegression() async throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.insertedWordsCount == 5_000)

        let clock = ContinuousClock()
        let snapshotDuration = clock.measure {
            let snap = VocabularyStatisticsService.computeSnapshot(context: context)
            #expect(snap.totalUniqueWords >= 5_000)
            #expect(snap.builtInCollectionsCount >= 25)
        }

        let topics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let ffTopics = topics.filter { $0.sourceName == ForumFlashImporter.sourceName }
        let eduCol = try #require(ffTopics.first { $0.sourceFile == "forumflash-education-learning.csv" })
        CollectionManagementService.addBuiltInCollectionToLibrary(eduCol, context: context)

        let paginationDuration = clock.measure {
            let sorted = eduCol.words.sorted { $0.word < $1.word }
            let firstPage = CollectionDetailView.paginatedSlice(from: sorted, page: 1, pageSize: 40)
            #expect(firstPage.count == 40)
        }

        print("[V26 BENCHMARK] Home snapshot over 5000+ words: \(snapshotDuration) | Collection page(40): \(paginationDuration)")

        // Complete 3 stages on 3 words & verify Shield Quiz excludes New Words
        let now = Date()
        let chosen = Array(eduCol.words.prefix(3))
        for w in chosen {
            w.markFamiliarized(at: now)
            let sid = UUID()
            _ = srs.applyStageAttempt(to: w, stage: .multipleChoice, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .speaking, isCorrect: true, at: now, sessionID: sid)
        }
        try context.save()
        #expect(eduCol.fastLearnedWordsCount == 3)

        let shieldWords = QuizEngine.fetchWordsForShieldUnlock(context: context, count: 3, now: now.addingTimeInterval(60))
        #expect(shieldWords.count == 3)
        #expect(shieldWords.allSatisfy { $0.memoryLevel != WordMemoryLevel.newWord })
        #expect(Set(shieldWords.map(\.id)) == Set(chosen.map(\.id)))
    }

    // MARK: - V27.0 Tab Switch Lag Fix, Swipe Remove/Delete, Settings Cleanup & Limits Migration Tests (TC01-TC35)

    @Test("V27.0 TC01-TC08: Targeted statistics snapshot over 5000+ ForumFlash words, cache reuse & zero re-import")
    @MainActor
    func testV27_TC01_TC08_FastStatisticsSnapshotCacheAndNoReimport() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.filesProcessed == 25)
        #expect(report.insertedWordsCount == 5_000)

        let ffTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
            .filter { $0.sourceName == ForumFlashImporter.sourceName }
            .sorted { $0.name < $1.name }

        // Add 5 ForumFlash collections (1,000 words) to library and practice 2 words through 3 stages
        for topic in ffTopics.prefix(5) {
            CollectionManagementService.addBuiltInCollectionToLibrary(topic, context: context)
        }
        let firstCollection = try #require(ffTopics.first)
        let now = Date()
        for w in firstCollection.words.prefix(2) {
            w.markFamiliarized(at: now)
            let sid = UUID()
            _ = srs.applyStageAttempt(to: w, stage: .multipleChoice, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .speaking, isCorrect: true, at: now, sessionID: sid)
        }
        firstCollection.recalculateCachedSummary(now: now)
        try context.save()

        let statsService = VocabularyStatisticsService()
        let clock = ContinuousClock()
        var firstSnap: VocabularyLibrarySnapshot = .empty
        let firstComputeDuration = clock.measure {
            firstSnap = statsService.refreshIfNeeded(context: context, force: true, now: now)
        }
        #expect(firstSnap.totalUniqueWords >= 5_000)
        #expect(firstSnap.libraryWordsCount >= 1_000)
        #expect(firstSnap.familiarCount == 2)
        #expect(firstSnap.learnedTotalCount == 2)

        // Simulating rapid tab switches within 30s reuses cached snapshot in O(1) without DB queries
        var cachedSnap: VocabularyLibrarySnapshot = .empty
        let cachedDuration = clock.measure {
            cachedSnap = statsService.refreshIfNeeded(context: context, force: false, now: now.addingTimeInterval(2.0))
        }
        #expect(cachedSnap == firstSnap)

        // Startup readiness check sees all 25 ForumFlash topics ready in O(1) without re-importing CSVs
        let isReady = ForumFlashImporter.checkTopicsReady(
            existingTopics: ffTopics,
            expectedFilenames: ForumFlashImporter.officialSpecs.map(\.filename)
        )
        #expect(isReady == true)

        print("[V27 BENCHMARK] Targeted snapshot (5000+ words, 1000 in library): \(firstComputeDuration) | Tab-switch cache hit: \(cachedDuration)")
    }

    @Test("V27.0 TC09-TC16: Swipe Remove built-in vs Delete user collection, restore progress & preserve sort order")
    @MainActor
    func testV27_TC09_TC16_SwipeRemoveBuiltInDeleteUserCollectionAndReorderIsolation() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.insertedWordsCount == 5_000)

        let ffTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
            .filter { $0.sourceName == ForumFlashImporter.sourceName }
        let healthCol = try #require(ffTopics.first { $0.sourceFile == "forumflash-health-well-being.csv" })
        let travelCol = try #require(ffTopics.first { $0.sourceFile == "forumflash-tourism-travel.csv" })
        CollectionManagementService.addBuiltInCollectionToLibrary(healthCol, context: context)
        CollectionManagementService.addBuiltInCollectionToLibrary(travelCol, context: context)

        let now = Date()
        for w in healthCol.words.prefix(2) {
            w.markFamiliarized(at: now)
            let sid = UUID()
            _ = srs.applyStageAttempt(to: w, stage: .multipleChoice, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .speaking, isCorrect: true, at: now, sessionID: sid)
        }
        healthCol.recalculateCachedSummary(now: now)
        try context.save()
        #expect(healthCol.fastLearnedWordsCount == 2)

        // TC12-TC14: Built-in Remove ("Gỡ") removes from Home but retains words + SRS progress when re-added
        CollectionManagementService.removeBuiltInCollectionFromLibrary(healthCol, context: context, now: now)
        #expect(healthCol.isAddedToLibrary == false)
        #expect(healthCol.isEnabledForStudy == false)
        #expect(healthCol.words.count == 200)

        CollectionManagementService.addBuiltInCollectionToLibrary(healthCol, context: context, now: now)
        #expect(healthCol.isAddedToLibrary == true)
        #expect(healthCol.fastLearnedWordsCount == 2)

        // TC15: Deleting a user-created collection removes only the topic and keeps all vocabulary words intact
        let customCol = VocabularyTopic(
            name: "Ghi chú cá nhân V27",
            iconName: "bookmark.fill",
            colorHex: "0EA5E9",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.userCreated.rawValue
        )
        context.insert(customCol)
        let customWord = VocabularyWord(
            word: "serendipity",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "sự tình cờ may mắn",
            topics: [customCol]
        )
        context.insert(customWord)
        try context.save()

        let deleteOutcome = CollectionManagementService.deleteUserCreatedCollection(customCol, context: context, now: now)
        #expect(deleteOutcome.didDeleteCollection == true)
        #expect(deleteOutcome.retainedWordsCount == 1)
        let remainingCustomWords = try context.fetch(FetchDescriptor<VocabularyWord>())
            .filter { $0.id == customWord.id }
        #expect(remainingCustomWords.count == 1)

        // TC16: Reorder preserves all remaining collections safely
        let reordered = CollectionManagementService.reorderCollection(
            draggedID: travelCol.id,
            targetID: healthCol.id,
            in: [healthCol, travelCol],
            context: context
        )
        #expect(reordered.map(\.id) == [travelCol.id, healthCol.id])
        #expect(travelCol.sortOrder == 0)
        #expect(healthCol.sortOrder == 1)
    }

    @Test("V27.0 TC17-TC35: Legacy sessionReset migration preserves tokens/durations + async cache check + Shield regression")
    @MainActor
    func testV27_TC17_TC35_LegacySessionResetMigrationAndShieldRewardRegression() async throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let sampleTokenData = Data([0x62, 0x70, 0x6C, 0x69, 0x73, 0x74, 0x01, 0x09])

        let legacySessionRule = AppLimitRule(
            appDisplayName: "TikTok",
            applicationTokenData: sampleTokenData,
            limitDurationSeconds: 180,
            rewardDurationSeconds: 1800,
            isEnabled: true,
            limitModeRaw: AppLimitMode.sessionReset.rawValue
        )
        let legacyZeroRewardRule = AppLimitRule(
            appDisplayName: "Instagram",
            applicationTokenData: sampleTokenData,
            limitDurationSeconds: 120,
            rewardDurationSeconds: 0,
            isEnabled: true,
            limitModeRaw: AppLimitMode.sessionReset.rawValue
        )
        let modernRewardRule = AppLimitRule(
            appDisplayName: "YouTube",
            applicationTokenData: sampleTokenData,
            limitDurationSeconds: 300,
            rewardDurationSeconds: 2400,
            isEnabled: false,
            limitModeRaw: AppLimitMode.rewardTime.rawValue
        )
        context.insert(legacySessionRule)
        context.insert(legacyZeroRewardRule)
        context.insert(modernRewardRule)
        try context.save()

        // TC24: Legacy rules migrate cleanly to rewardTime while preserving token & settings
        let migratedCount = AppLimitRule.migrateLegacySessionResetRulesIfNeeded(context: context)
        #expect(migratedCount == 2)
        #expect(legacySessionRule.limitMode == .rewardTime)
        #expect(legacySessionRule.limitDurationSeconds == 180)
        #expect(legacySessionRule.rewardDurationSeconds == 1800)
        #expect(legacySessionRule.applicationTokenData == sampleTokenData)
        #expect(legacySessionRule.isEnabled == true)

        #expect(legacyZeroRewardRule.limitMode == .rewardTime)
        #expect(legacyZeroRewardRule.rewardDurationSeconds == 2400)
        #expect(modernRewardRule.isEnabled == false)

        // Idempotent second run migrates 0 rules
        let secondPass = AppLimitRule.migrateLegacySessionResetRulesIfNeeded(context: context)
        #expect(secondPass == 0)

        // Async disk cache formatting runs safely off MainActor
        #if canImport(UIKit)
        let formattedSize = await VocabularyIllustrationService.shared.formattedDiskCacheSizeAsync()
        #expect(!formattedSize.isEmpty)
        #endif

        // Shield Quiz still fetches learned words cleanly
        let srs = SRSEngine()
        let col = VocabularyTopic(name: "Shield Verify V27", isDefault: false, isEnabled: true, isInMyLibrary: true)
        context.insert(col)
        let now = Date()
        for idx in 1...3 {
            let w = VocabularyWord(word: "verify\(idx)", partOfSpeech: "verb", ipa: "", vietnameseMeaning: "xác minh \(idx)", topics: [col])
            context.insert(w)
            w.markFamiliarized(at: now)
            let sid = UUID()
            _ = srs.applyStageAttempt(to: w, stage: .multipleChoice, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .writing, isCorrect: true, at: now, sessionID: sid)
            _ = srs.applyStageAttempt(to: w, stage: .speaking, isCorrect: true, at: now, sessionID: sid)
        }
        try context.save()

        let shieldWords = QuizEngine.fetchWordsForShieldUnlock(context: context, count: 3, now: now.addingTimeInterval(60))
        #expect(shieldWords.count == 3)
        #expect(shieldWords.allSatisfy { $0.memoryLevel != WordMemoryLevel.newWord })
    }

    // MARK: - V28.1 Complete Rebranding (VocabShield -> Scrollingo) Verification (TC01-TC21)

    @Test("V28.1 TC01-TC21: Scrollingo display/brand names & renamed symbols active while signed technical identifiers stay intact")
    @MainActor
    func testV28_TC01_TC21_CompleteScrollingoRebrandingAndTechnicalIdentifierPreservation() throws {
        // TC01 & TC20: App Display Name and CFBundleName are "Scrollingo", while signed Bundle ID remains "com.vocabshield.app"
        let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        let bundleName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
        #expect(displayName == "Scrollingo")
        #expect(bundleName == "Scrollingo")
        #expect(Bundle.main.bundleIdentifier == "com.vocabshield.app")

        // TC15: App Group identifier preserved for Screen Time extensions + SwiftData container isolation safety
        #expect(SharedScreenTimeStore.appGroupID == "group.com.vocabshield.app")
        #expect(ScreenTimeConstants.limitActivityRawName == "com.vocabshield.monitoring")
        #expect(ScreenTimeConstants.rewardActivityRawName == "com.vocabshield.reward")

        // TC02: Notification & Shield user-facing copy show "Scrollingo" without "VocabShield" or legacy "Mầm"
        let sample = VocabularyWord(
            word: "cascade",
            partOfSpeech: "noun",
            ipa: "/kæˈskeɪd/",
            vietnameseMeaning: "dòng thác",
            exampleSentence: "A cascade of leaves fell from the tree."
        )
        let notifPayload = NotificationScheduler.formatPayload(word: sample)
        #expect(notifPayload.title.contains("Scrollingo"))
        #expect(!notifPayload.title.localizedCaseInsensitiveContains("VocabShield"))
        #expect(!notifPayload.title.contains("Mầm"))

        let shieldContent = ShieldConfigurationService.shared.makeShieldContent(appName: "TikTok", remainingEmergencyUses: 2)
        #expect(shieldContent.title.contains("Scrollingo"))
        #expect(!shieldContent.title.contains("Mầm"))
        #expect(!shieldContent.title.localizedCaseInsensitiveContains("VocabShield"))
        #expect(shieldContent.deepLinkURL.scheme == "scrollingo")

        // TC07 & TC16: Renamed Screen Time Extension classes instantiate and return Scrollingo Shield configuration
        let shieldSource = ScrollingoShieldConfigurationDataSource()
        let config = shieldSource.buildShieldConfiguration(appName: "TikTok")
        #expect(config.title?.text.contains("Scrollingo") == true)
        #expect(config.title?.text.localizedCaseInsensitiveContains("VocabShield") == false)
        _ = ScrollingoDeviceActivityMonitor()
        _ = ScrollingoShieldActionDelegate()

        // TC09 & TC10: SwiftData + ForumFlash pipeline still operates cleanly after symbol rebranding
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let ffReport = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(ffReport.filesProcessed == 25)
        #expect(ffReport.insertedWordsCount == 5_000)
    }

    // MARK: - V29.0 Complete Quiz UI Redesign & Regression Checks (TC01-TC24)

    @Test("V29.0 TC01-TC24: Quiz metrics, speaking UI states, MC/Writing validation, 4-fail Not Remembered & Shield Quiz integrity")
    @MainActor
    func testV29_TC01_TC24_QuizRedesignProgressMetricsStatesWrongLimitAndShieldRegression() throws {
        // TC11 & TC14: Progress ratio only advances on genuinely completed unique steps & clamps safely
        #expect(QuizSessionMetrics.progressRatio(completedUniqueCount: 0, totalUniqueCount: 0) == 0.0)
        #expect(QuizSessionMetrics.progressRatio(completedUniqueCount: 0, totalUniqueCount: 10) == 0.0)
        #expect(QuizSessionMetrics.progressRatio(completedUniqueCount: 4, totalUniqueCount: 10) == 0.4)
        #expect(QuizSessionMetrics.progressRatio(completedUniqueCount: 14, totalUniqueCount: 10) == 1.0)

        #expect(QuizSessionMetrics.formatStudyDuration(seconds: 0) == "0s")
        #expect(QuizSessionMetrics.formatStudyDuration(seconds: 42) == "42s")
        #expect(QuizSessionMetrics.formatStudyDuration(seconds: 125) == "2p 05s")

        // TC09 & TC10: Speaking 4 states expose clear localized labels
        #expect(!QuizSpeakingUIState.idle.statusTitle.isEmpty)
        #expect(!QuizSpeakingUIState.listening.statusTitle.isEmpty)
        #expect(!QuizSpeakingUIState.processing.statusTitle.isEmpty)
        #expect(!QuizSpeakingUIState.result.statusTitle.isEmpty)
        #expect(QuizOptionVisualState.selected != QuizOptionVisualState.correct)

        // TC03, TC08 & TC10: Existing validation rules preserved without accepting fabricated synonyms
        #expect(QuizEngine.evaluateMultipleChoice(selectedOption: "Đáng tin cậy", correctMeaning: " đáng tin cậy ") == true)
        #expect(QuizEngine.evaluate(userAnswer: "  Reliable ", targetWord: "reliable", hintLevel: .none).isSuccess == true)
        #expect(QuizEngine.evaluate(userAnswer: "trustworthy", targetWord: "reliable", hintLevel: .none).isSuccess == false)
        #expect(QuizEngine.evaluateSpeakingTranscript(transcript: "it is reliable!", targetWord: "reliable") == true)

        // TC12, TC13 & TC15: Wrong 4th time marks word Not Remembered without adding a 5th memory level
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let collection = VocabularyTopic(name: "V29 Quiz Audit", isDefault: false, isEnabled: true, isInMyLibrary: true)
        context.insert(collection)

        let hardWord = VocabularyWord(
            word: "ephemeral",
            partOfSpeech: "adjective",
            ipa: "/ɪˈfem.ər.əl/",
            vietnameseMeaning: "phù du, ngắn ngủi",
            topics: [collection]
        )
        let familiarWord = VocabularyWord(
            word: "resilient",
            partOfSpeech: "adjective",
            ipa: "/rɪˈzɪl.i.ənt/",
            vietnameseMeaning: "kiên cường",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            topics: [collection]
        )
        let solidWord = VocabularyWord(
            word: "coherent",
            partOfSpeech: "adjective",
            ipa: "/kəʊˈhɪə.rənt/",
            vietnameseMeaning: "mạch lạc",
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            topics: [collection]
        )
        let masteredWord = VocabularyWord(
            word: "eloquent",
            partOfSpeech: "adjective",
            ipa: "/ˈel.ə.kwənt/",
            vietnameseMeaning: "hùng biện",
            learningStatusRaw: "mastered",
            repetitionLevel: 5,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            topics: [collection]
        )
        context.insert(hardWord)
        context.insert(familiarWord)
        context.insert(solidWord)
        context.insert(masteredWord)
        try context.save()

        let sessionID = UUID()
        let now = Date()
        for attempt in 1...3 {
            let outcome = srs.applyStageAttempt(
                to: hardWord,
                stage: .writing,
                isCorrect: false,
                userResponse: "wrong\(attempt)",
                attemptNumber: attempt,
                sessionFailCountForWord: attempt - 1,
                at: now,
                sessionID: sessionID
            )
            #expect(outcome.isMarkedNotRememberedInSession == false)
        }
        let fourthOutcome = srs.applyStageAttempt(
            to: hardWord,
            stage: .writing,
            isCorrect: false,
            userResponse: "wrong4",
            attemptNumber: 4,
            sessionFailCountForWord: 3,
            at: now,
            sessionID: sessionID
        )
        #expect(fourthOutcome.isMarkedNotRememberedInSession == true)
        #expect(WordMemoryLevel.allCases.count == 4)

        // TC16: Shield Unlock strictly selects learned words (Familiar/Solid/Mastered) and skips New Words
        let shieldPicked = QuizEngine.fetchWordsForShieldUnlock(context: context, count: 3, now: now)
        #expect(shieldPicked.count == 3)
        #expect(shieldPicked.allSatisfy { $0.memoryLevel != WordMemoryLevel.newWord })
        #expect(!shieldPicked.contains(where: { $0.id == hardWord.id }))
    }

    // MARK: - V30.0 Contextual Learning, CEFR A1-C2 Priority, Unified SRS & Shield Quiz Tests (§8)

    @Test("V30.0 TC01-TC06: Interleaved CEFR A1-C2 priority, round-robin Collections, disabled filter, multi-collection dedupe, homograph preservation & anomaly audit")
    @MainActor
    func testV30_01_PriorityOrderingRoundRobinDuplicatesAndMissingCEFR() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let now = Date(timeIntervalSince1970: 1_764_000_000)

        let colA = VocabularyTopic(name: "Col A", isDefault: false, isEnabled: true, isInMyLibrary: true, sortOrder: 0)
        let colB = VocabularyTopic(name: "Col B (Ít từ)", isDefault: false, isEnabled: true, isInMyLibrary: true, sortOrder: 1)
        let colC = VocabularyTopic(name: "Col C", isDefault: false, isEnabled: true, isInMyLibrary: true, sortOrder: 2)
        let colOff = VocabularyTopic(name: "Col Off", isDefault: false, isEnabled: false, isInMyLibrary: true, sortOrder: 3)
        context.insert(colA)
        context.insert(colB)
        context.insert(colC)
        context.insert(colOff)

        // A1 & A2 & B2 (B1 intentionally empty to verify empty-level skip) across 3 Collections + shared word + homograph + missing/weird level
        let a1A1 = VocabularyWord(word: "alpha", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "alpha", cefrLevel: "A1", topics: [colA])
        let a1A2 = VocabularyWord(word: "beta", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "beta", cefrLevel: "A1", topics: [colA])
        let a1B1 = VocabularyWord(word: "gamma", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "gamma", cefrLevel: "A1", topics: [colB])
        let a1C1 = VocabularyWord(word: "delta", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "delta", cefrLevel: "A1", topics: [colC])
        let sharedA2 = VocabularyWord(word: "shared_a2", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "chung 2 bộ", cefrLevel: "A2", topics: [colA, colB])
        let bankFinanceB2 = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "ngân hàng", cefrLevel: "B2", topics: [colA])
        let bankRiverB2 = VocabularyWord(word: "bank", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "bờ sông", cefrLevel: "B2", topics: [colC])
        let offA1 = VocabularyWord(word: "disabled_a1", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "bị tắt", cefrLevel: "A1", topics: [colOff])
        let missingCEFR = VocabularyWord(word: "unleveled", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "thiếu level", cefrLevel: nil, topics: [colA])
        let weirdCEFR = VocabularyWord(word: "weird_lvl", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "level lạ", cefrLevel: "B1+", topics: [colB])

        for w in [a1A1, a1A2, a1B1, a1C1, sharedA2, bankFinanceB2, bankRiverB2, offA1, missingCEFR, weirdCEFR] {
            context.insert(w)
        }
        try context.save()

        // 1. Học từ mới: ưu tiên A1 (luân phiên colA -> colB -> colC -> colA) rồi sang A2, bỏ qua bộ tắt, không tự gán level thiếu/lạ
        let newPick = VocabularyRecommendationEngine.selectNewWordsToLearn(
            from: [colA, colB, colC, colOff],
            count: 5,
            now: now
        )
        #expect(newPick.words.count == 5)
        // 4 từ A1 đầu tiên luân phiên colA(a1A1), colB(a1B1), colC(a1C1), colA(a1A2), tiếp theo đến A2(sharedA2)
        #expect(newPick.words[0].id == a1A1.id)
        #expect(newPick.words[1].id == a1B1.id)
        #expect(newPick.words[2].id == a1C1.id)
        #expect(newPick.words[3].id == a1A2.id)
        #expect(newPick.words[4].id == sharedA2.id)
        #expect(!newPick.words.contains(where: { $0.id == offA1.id }))

        // Không gộp 2 từ trùng chữ khác nghĩa khi lấy nhiều hơn; từ chung colA+colB chỉ chọn đúng 1 lần; CEFR lạ/thiếu được ghi nhận & giữ nguyên
        let allNewPick = VocabularyRecommendationEngine.selectNewWordsToLearn(
            from: [colA, colB, colC, colOff],
            count: 20,
            now: now
        )
        let bankPicked = allNewPick.words.filter { $0.word == "bank" }
        #expect(bankPicked.count == 2)
        #expect(allNewPick.words.filter { $0.id == sharedA2.id }.count == 1)
        #expect(allNewPick.audit.missingLevelCount == 1)
        #expect(allNewPick.audit.unrecognizedLevelCount == 1)
        #expect(missingCEFR.cefrLevel == nil)
        #expect(weirdCEFR.cefrLevel == "B1+")

        // 2. Giới hạn trong 1 Collection cụ thể khi người dùng mở bài trong Collection đó
        let scopedB = VocabularyRecommendationEngine.selectNewWordsInCollection(colB, count: 5, now: now)
        #expect(scopedB.words.contains(where: { $0.id == a1B1.id }))
        #expect(!scopedB.words.contains(where: { $0.id == a1A1.id }))

        // 3. Ôn tập & Quiz: quá hạn lâu hơn trong cùng level -> sai/gợi ý khi cùng hạn -> luân phiên Collection khi hòa -> nhóm đến hạn trước nhóm bổ sung
        let srs = SRSEngine()
        let pastDay = now.addingTimeInterval(-86400)
        for w in [a1A1, a1A2, a1B1, a1C1, sharedA2, bankFinanceB2] {
            _ = srs.applyLearningAttempt(to: w, exerciseKind: .recallTyping, result: .correctFirstTry, at: pastDay, sessionID: UUID())
        }
        // Đặt ngày đến hạn cụ thể:
        // - a1A1, a1B1, a1C1: A1 đến hạn (cùng hạn -3600s, nhưng a1A1 có lịch sử sai -> a1A1 trước, sau đó a1B1/a1C1 luân phiên)
        // - a1A2: A1 CHƯA đến hạn (+7200s) -> phải đứng SAU toàn bộ từ A2 đến hạn!
        // - sharedA2: A2 đến hạn (-7200s)
        // - bankFinanceB2: B2 đến hạn (-10800s)
        a1A1.nextReviewAt = now.addingTimeInterval(-3600)
        a1A1.incorrectCount = 2
        a1B1.nextReviewAt = now.addingTimeInterval(-3600)
        a1C1.nextReviewAt = now.addingTimeInterval(-3600)
        a1A2.nextReviewAt = now.addingTimeInterval(7200) // A1 chưa đến hạn!
        sharedA2.nextReviewAt = now.addingTimeInterval(-7200)
        bankFinanceB2.nextReviewAt = now.addingTimeInterval(-10800)
        try context.save()

        let reviewPick5 = VocabularyRecommendationEngine.selectReviewAndQuizWords(
            from: [colA, colB, colC],
            count: 5,
            now: now
        )
        #expect(reviewPick5.words.count == 5)
        #expect(reviewPick5.dueCount == 5)
        #expect(reviewPick5.supplementaryCount == 0)
        // Thứ tự V2: ưu tiên quá hạn lâu hơn trước không bị rào cản CEFR (-10800s -> -7200s -> -3600s + troubleScore + roundRobin Collection).
        // Tuyệt đối KHÔNG lấy A1 chưa đến hạn (a1A2) trước từ đã đến hạn!
        #expect(reviewPick5.words[0].id == bankFinanceB2.id)
        #expect(reviewPick5.words[1].id == sharedA2.id)
        #expect(reviewPick5.words[2].id == a1A1.id)
        #expect(reviewPick5.words[3].id == a1B1.id)
        #expect(reviewPick5.words[4].id == a1C1.id)

        // Đặt thêm 3 từ A2 quá hạn -4000s, -3000s, -2000s; với 5 câu, những từ quá hạn sâu nhất lên đầu
        a1A2.nextReviewAt = now.addingTimeInterval(86400) // not due A1
        let a2_1 = VocabularyWord(word: "a2_one", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "một", cefrLevel: "A2", topics: [colA])
        let a2_2 = VocabularyWord(word: "a2_two", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "hai", cefrLevel: "A2", topics: [colB])
        let a2_3 = VocabularyWord(word: "a2_three", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "ba", cefrLevel: "A2", topics: [colC])
        for (idx, w) in [a2_1, a2_2, a2_3].enumerated() {
            context.insert(w)
            _ = srs.applyLearningAttempt(to: w, exerciseKind: .recallTyping, result: .correctFirstTry, at: pastDay, sessionID: UUID())
            w.nextReviewAt = now.addingTimeInterval(-Double(4000 - idx * 1000)) // quá hạn lâu nhất là a2_1
        }
        try context.save()

        let specExamplePick = VocabularyRecommendationEngine.selectReviewAndQuizWords(
            from: [colA, colB, colC],
            count: 5,
            now: now
        )
        #expect(specExamplePick.words.count == 5)
        #expect(specExamplePick.words[0].id == bankFinanceB2.id) // -10800s
        #expect(specExamplePick.words[1].id == sharedA2.id)      // -7200s
        #expect(specExamplePick.words[2].id == a2_1.id)          // -4000s
        #expect(specExamplePick.words[3].id == a1A1.id)          // -3600s (incorrectCount = 2)
        #expect(specExamplePick.words[4].id == a1B1.id)          // -3600s (colB)
    }

    @Test("V30.0 TC07-TC16: Contextual learning & Quiz sync, 4 result types, hint/after-reveal isolation, legacy compatibility, resume & PDF integrator")
    @MainActor
    func testV30_02_MemoryProgressionQuizSyncEmptyShortResumeAndPDFIntegrator() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let day0 = Date(timeIntervalSince1970: 1_765_000_000)

        let commCol = VocabularyTopic(name: "Communication", isDefault: true, isEnabled: true, isInMyLibrary: true)
        let workCol = VocabularyTopic(name: "Work", isDefault: true, isEnabled: true, isInMyLibrary: true)
        context.insert(commCol)
        context.insert(workCol)

        // 1. Không có từ để ôn -> Quiz & Ôn từ trả về [] (TUYỆT ĐỐI không nhận New Word)
        let newWord1 = VocabularyWord(word: "greet", partOfSpeech: "verb", ipa: "/ɡriːt/", vietnameseMeaning: "chào hỏi", cefrLevel: "A1", topics: [commCol, workCol])
        context.insert(newWord1)
        try context.save()
        #expect(QuizEngine.fetchWordsForShieldUnlock(context: context, count: 3, now: day0).isEmpty)

        // 2. Xem thẻ, "Tôi biết từ này rồi" & Nhận diện đúng CHƯA nâng từ New Word lên Familiar
        newWord1.markFamiliarized(at: day0)
        #expect(newWord1.memoryLevel == .newWord)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .familiarization, result: .selfReportedKnown, at: day0, sessionID: UUID())
        #expect(newWord1.memoryLevel == .newWord)
        #expect(newWord1.selfReportedKnownAt != nil)

        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recognitionMeaning, result: .correctFirstTry, at: day0, sessionID: UUID())
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recognitionContext, result: .correctFirstTry, at: day0, sessionID: UUID())
        #expect(newWord1.memoryLevel == .newWord)
        #expect(newWord1.recognitionCorrectCount == 2)

        // Đúng có gợi ý hoặc đúng sau xem đáp án KHÔNG lên Familiar và gắn Cần ôn thêm
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallTyping, result: .correctWithHint, hintLevel: 1, at: day0, sessionID: UUID())
        #expect(newWord1.memoryLevel == .newWord)
        #expect(newWord1.isFlaggedForExtraReview == true)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallTyping, result: .correctAfterReveal, at: day0, sessionID: UUID())
        #expect(newWord1.memoryLevel == .newWord)

        // Tự nhớ đúng độc lập -> lên Familiar + chỉ cập nhật tiến độ 1 lần dù thuộc 2 Collection
        let sessionA = UUID()
        let beforeRecordsCount = newWord1.reviewRecords.count
        let promoteOutcome = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallCloze, result: .correctFirstTry, hintLevel: 0, at: day0, sessionID: sessionA)
        #expect(promoteOutcome.didPromoteMemoryLevel == true)
        #expect(newWord1.memoryLevel == .familiar)
        #expect(newWord1.reviewRecords.count == beforeRecordsCount + 1)
        #expect(commCol.fastLearnedWordsCount == 1)
        #expect(workCol.fastLearnedWordsCount == 1)

        // Làm đúng nhiều lần trong cùng session hoặc sau 1 giờ -> chỉ ghi luyện thêm, KHÔNG lên Solid
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: sessionA)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0.addingTimeInterval(3600), sessionID: UUID())
        #expect(newWord1.memoryLevel == .familiar)

        // Làm đúng trắc nghiệm cách ngày KHÔNG tự nâng Solid/Mastered
        let day2 = day0.addingTimeInterval(86400 * 2)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recognitionMeaning, result: .correctFirstTry, at: day2, sessionID: UUID())
        #expect(newWord1.memoryLevel == .familiar)

        // Làm tự nhớ độc lập qua các lượt cách quãng -> Familiar -> Solid, và chỉ lên Mastered khi đạt phát âm >= 80%
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallTyping, result: .correctFirstTry, at: day2, sessionID: UUID())
        #expect(newWord1.memoryLevel == .solid)
        let day6 = day2.addingTimeInterval(86400 * 4)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallTyping, result: .correctFirstTry, at: day6, sessionID: UUID())
        #expect(newWord1.memoryLevel == .solid)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .speaking, result: .correctFirstTry, at: day6, sessionID: UUID())
        #expect(newWord1.isSpeakingPassed == true)
        #expect(newWord1.memoryLevel == .solid) // Cần đủ lượt cách quãng trên >= 2 ngữ cảnh khác nhau (§4)
        #expect(newWord1.nextReviewAt > day6)

        // 3. Từ có ít hơn số câu Quiz yêu cầu (2 từ / 3 câu) & Quiz cập nhật sai ngay cả khi hoàn thành mở khóa
        let word2 = VocabularyWord(word: "reply", partOfSpeech: "verb", ipa: "", vietnameseMeaning: "trả lời", cefrLevel: "A1", topics: [commCol])
        context.insert(word2)
        _ = srs.applyLearningAttempt(to: word2, exerciseKind: .recallTyping, result: .correctFirstTry, at: day0, sessionID: UUID())
        try context.save()

        let dueNow = day6.addingTimeInterval(86400 * 10)
        let shortShieldPick = QuizEngine.fetchWordsForShieldUnlock(context: context, count: 3, now: dueNow)
        #expect(shortShieldPick.count == 2) // Trả đúng 2 từ đã học, không độn New Word hoặc lặp
        let quizQueue = QuizEngine.buildReviewOrShieldQuizQueue(for: shortShieldPick, allPoolWords: shortShieldPick, seed: 9)
        #expect(quizQueue.count == 2)

        // Trong Shield Quiz: sai 1 câu (word2), đúng 1 câu ngữ cảnh mới (newWord1) -> tiến độ & Cần ôn thêm lưu thật dù mở khóa thành công
        let quizSess = UUID()
        _ = srs.applyLearningAttempt(to: word2, exerciseKind: .recallTyping, result: .incorrect, sessionType: "shieldUnlock", at: dueNow, sessionID: quizSess)
        _ = srs.applyLearningAttempt(to: newWord1, exerciseKind: .recallCloze, result: .correctFirstTry, sessionType: "shieldUnlock", at: dueNow, sessionID: quizSess, contextFingerprint: "ctx-shield-2")
        #expect(word2.isFlaggedForExtraReview == true)
        #expect(word2.incorrectCount >= 1)
        #expect(word2.memoryLevel == .familiar) // Không bị đánh dấu Mastered hoặc xoá sai
        #expect(newWord1.memoryLevel == .mastered)

        // 4. Chuẩn hoá chữ hoa / khoảng trắng nhưng giữ đúng giới từ & cấu trúc
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "   MAKE   time   for ", expectedAnswer: "make time for") == .correctFirstTry)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "make time", expectedAnswer: "make time for") == .incorrect)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "have time for", expectedAnswer: "make time for") == .incorrect)

        // 5. Legacy user data (memoryLevelRaw == nil) giữ nguyên cấp độ nhớ
        let legacySolid = VocabularyWord(
            word: "legacy_word",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "từ cũ",
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            multipleChoicePassed: true,
            writingPassed: true,
            speakingPassed: true,
            cefrLevel: "B1",
            topics: [commCol]
        )
        context.insert(legacySolid)
        #expect(legacySolid.memoryLevelRaw == nil)
        #expect(legacySolid.memoryLevel == .solid)
        #expect(legacySolid.isLearned == true)

        // 6. ContextualLessonIntegrator (tích hợp bài kiểu "have time for" vs "make time for" vào Collection có sẵn, không tạo bộ mới)
        let topicsBefore = try context.fetch(FetchDescriptor<VocabularyTopic>()).count
        let timeEntries = [
            ContextualLessonEntry(
                term: "have time for",
                partOfSpeech: "Cụm động từ",
                vietnameseMeaning: "có thời gian cho việc gì",
                cefrLevel: "A2",
                exampleSentence: "I rarely have time for long phone calls during work.",
                exampleTranslation: "Tôi hiếm khi có thời gian cho những cuộc gọi dài trong giờ làm.",
                inSentenceExplanation: "Dùng have time for để diễn tả việc sẵn có quỹ thời gian (trạng thái khách quan).",
                usageComparisonNote: "have time for diễn tả có sẵn thời gian; make time for nhấn mạnh chủ động thu xếp thời gian dù bận.",
                contextualPromptQuestion: "Khi muốn nói bản thân sẵn có thời gian cho một cuộc họp nhanh:",
                contextualClozeSentence: "Do you [ ______ ] a quick chat before lunch?",
                contextualClozeAnswer: "have time for"
            ),
            ContextualLessonEntry(
                term: "make time for",
                partOfSpeech: "Cụm động từ",
                vietnameseMeaning: "chủ động thu xếp thời gian cho",
                cefrLevel: "B1",
                exampleSentence: "She always makes time for her team members despite a tight schedule.",
                exampleTranslation: "Cô ấy luôn thu xếp thời gian cho đồng đội dù lịch trình dày đặc.",
                inSentenceExplanation: "Dùng make time for để nhấn mạnh sự ưu tiên và chủ động sắp xếp.",
                usageComparisonNote: "Khác với have time for (có sẵn thời gian), make time for thể hiện nỗ lực ưu tiên.",
                contextualPromptQuestion: "Bạn rất bận nhưng vẫn cố gắng sắp xếp 15 phút để gọi cho gia đình:",
                contextualClozeSentence: "Even on busy days, try to [ ______ ] regular exercise.",
                contextualClozeAnswer: "make time for"
            )
        ]
        let integrationReport = ContextualLessonIntegrator.integrate(
            entries: timeEntries,
            preferredCollectionNames: ["Communication", "Language & Communication"],
            context: context,
            now: dueNow
        )
        #expect(integrationReport.insertedCount == 2)
        #expect(integrationReport.targetCollectionID == commCol.id)
        #expect(try context.fetch(FetchDescriptor<VocabularyTopic>()).count == topicsBefore)

        // 7. Lưu và khôi phục phiên học dở (ActiveLearningSessionStore) không đổi danh sách khi tắt/bật Collection
        let snapshot = ActiveLearningSessionSnapshot(
            sessionID: UUID(),
            title: "Học từ mới",
            modeRaw: "newWords",
            orderedWordIDs: [newWord1.id, word2.id],
            familiarizationWordIDs: [newWord1.id],
            familiarizationIndex: 0,
            isInFamiliarizationPhase: false,
            queue: QuizEngine.buildContextualLearningQueue(for: [newWord1, word2], allPoolWords: [newWord1, word2]),
            initialQueueCount: 4,
            currentIndex: 1
        )
        ActiveLearningSessionStore.save(snapshot)
        let loaded = try #require(ActiveLearningSessionStore.load())
        #expect(loaded.orderedWordIDs == [newWord1.id, word2.id])
        #expect(loaded.currentIndex == 1)
        ActiveLearningSessionStore.clear()
        #expect(ActiveLearningSessionStore.load() == nil)
    }

    @Test("V30.0 TC17: Real Huy_Forum_Vocabulary.pdf Section 2 integration into existing Communication Collection, idempotency, progress preservation, no fabricated CEFR, contrast distractors & strict grading")
    @MainActor
    func testV30_03_HuyForumTimeAndAvailabilityPDFIntegration() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let srs = SRSEngine()
        let now = Date(timeIntervalSince1970: 1_766_000_000)

        let commCol = VocabularyTopic(
            name: "Communication",
            iconName: "bubble.left.and.bubble.right.fill",
            colorHex: "3B82F6",
            isDefault: true,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.builtIn.rawValue
        )
        let unrelatedCol = VocabularyTopic(name: "Daily Life", isDefault: true, isEnabled: true, isInMyLibrary: true)
        context.insert(commCol)
        context.insert(unrelatedCol)

        // Thẻ "have time for" đã tồn tại và đang có tiến độ + ReviewRecord thật -> phải giữ nguyên id & tiến độ
        let existingID = UUID()
        let existingHaveTime = VocabularyWord(
            id: existingID,
            word: "have time for",
            partOfSpeech: "phrase",
            ipa: "",
            vietnameseMeaning: "có thời gian cho việc gì",
            exampleSentence: "Do you have time for coffee?",
            exampleTranslation: "Bạn có thời gian uống cà phê không?",
            topics: [commCol]
        )
        let unrelatedWord = VocabularyWord(
            word: "window",
            partOfSpeech: "noun",
            ipa: "/ˈwɪn.dəʊ/",
            vietnameseMeaning: "cửa sổ",
            cefrLevel: "A1",
            topics: [unrelatedCol]
        )
        context.insert(existingHaveTime)
        context.insert(unrelatedWord)
        _ = srs.applyLearningAttempt(to: existingHaveTime, exerciseKind: .recallTyping, result: .correctFirstTry, at: now.addingTimeInterval(-86400), sessionID: UUID())
        let originalReviewCount = existingHaveTime.reviewRecords.count
        #expect(existingHaveTime.memoryLevel == .familiar)
        #expect(originalReviewCount == 1)
        try context.save()

        let topicsBefore = try context.fetch(FetchDescriptor<VocabularyTopic>()).count

        // Lần tích hợp 1: chèn 5 cụm mới + bổ sung thẻ "have time for" sẵn có trong Communication, không tạo Collection mới
        let report1 = SampleVocabularySeeder.ensureHuyForumTimeAndAvailabilityLessonIntegrated(context: context, now: now)
        #expect(report1.skippedMissingCollection == false)
        #expect(report1.targetCollectionID == commCol.id)
        #expect(report1.insertedCount == 5)
        #expect(report1.updatedExistingCount == 1)
        #expect(try context.fetch(FetchDescriptor<VocabularyTopic>()).count == topicsBefore)

        // Lần tích hợp 2: hoàn toàn idempotent (0 chèn, 0 sửa)
        let report2 = SampleVocabularySeeder.ensureHuyForumTimeAndAvailabilityLessonIntegrated(context: context, now: now)
        #expect(report2.insertedCount == 0)
        #expect(report2.updatedExistingCount == 0)

        let commWords = commCol.words
        #expect(commWords.count == 6)

        // Bảo toàn tuyệt đối id & tiến độ thẻ đã học + bổ sung ví dụ, giải thích & so sánh từ PDF
        let updatedHaveTime = try #require(commWords.first(where: { $0.senseIdentifier == "huyforum.s2.have-time-for" }))
        #expect(updatedHaveTime.id == existingID)
        #expect(updatedHaveTime.memoryLevel == .familiar)
        #expect(updatedHaveTime.reviewRecords.count == originalReviewCount)
        #expect(updatedHaveTime.englishExamples.contains("I have time for a short walk before work."))
        #expect(!(updatedHaveTime.inSentenceExplanation ?? "").isEmpty)
        #expect(!(updatedHaveTime.usageComparisonNote ?? "").isEmpty)

        // Tuyệt đối không bịa CEFR vì PDF & dữ liệu sẵn có của 6 cụm đều không gắn CEFR; và câu cloze luôn khác ví dụ Làm quen
        for phrase in commWords {
            #expect(phrase.cefrLevel == nil)
            #expect(phrase.contextualPromptQuestion != nil)
            #expect(phrase.contextualClozeSentence != nil)
            #expect(phrase.contextualClozeSentence != phrase.exampleSentence)
        }

        // Xây hàng đợi contextual: Nhận diện chọn cụm ưu tiên các cụm đối lập cùng bài thay vì từ rác khác chủ đề
        let queue = QuizEngine.buildContextualLearningQueue(for: commWords, allPoolWords: commWords + [unrelatedWord], seed: 101)
        let haveTimeRec = try #require(queue.first(where: { $0.wordID == updatedHaveTime.id && $0.mode == .recognitionContext }))
        #expect(haveTimeRec.multipleChoiceOptions.contains("have time for"))
        let section2Terms = Set(SampleVocabularySeeder.huyForumTimeAndAvailabilityEntries.map(\.term))
        let peerOptionsCount = haveTimeRec.multipleChoiceOptions.filter { section2Terms.contains($0) }.count
        #expect(peerOptionsCount == 4)

        // Tự nhớ điền vào câu mới & Tự nhớ nhanh cho "be within reach"
        let withinReach = try #require(commWords.first(where: { $0.senseIdentifier == "huyforum.s2.be-within-reach" }))
        let clozeItem = QuizEngine.makeRecallItem(for: withinReach, quickCheck: false)
        #expect(clozeItem.mode == .recallCloze)
        #expect(clozeItem.expectedAnswer == "within reach")
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "  within   reach ", expectedAnswer: clozeItem.expectedAnswer, acceptedAnswers: clozeItem.acceptedAnswers) == .correctFirstTry)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "out of reach", expectedAnswer: clozeItem.expectedAnswer, acceptedAnswers: clozeItem.acceptedAnswers) == .incorrect)

        let quickItem = QuizEngine.makeRecallItem(for: withinReach, quickCheck: true)
        #expect(quickItem.mode == .quickRecall)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "be within reach", expectedAnswer: quickItem.expectedAnswer, acceptedAnswers: quickItem.acceptedAnswers) == .correctFirstTry)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "within reach", expectedAnswer: quickItem.expectedAnswer, acceptedAnswers: quickItem.acceptedAnswers) == .correctFirstTry)

        // Kiểm tra chặt giới từ và mẫu động từ theo PDF ("have access to", "can afford" vs "afford buying")
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "have access to", expectedAnswer: "have access to") == .correctFirstTry)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "have access", expectedAnswer: "have access to") == .incorrect)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "can afford", expectedAnswer: "can afford") == .correctFirstTry)
        #expect(QuizEngine.evaluateContextualRecall(userAnswer: "can afford buying", expectedAnswer: "can afford") == .incorrect)
    }

    @Test("V31.0 T1: All 10 Huy_Forum_Vocabulary.pdf topics (60 phrases) into existing Collections, idempotent, no fabricated CEFR, verified UK/US IPA & audio fallback")
    @MainActor
    func testV31_01_All10HuyForumPDFTopicsIntoExistingCollectionsAndVerifiedIPA() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let now = Date(timeIntervalSince1970: 1_767_000_000)

        let existingNames = [
            "Daily Life",
            "Communication",
            "Work",
            "IELTS / TOEIC",
            "Business",
            "Education",
            "Technology"
        ]
        for (idx, name) in existingNames.enumerated() {
            let topic = VocabularyTopic(
                name: name,
                isDefault: true,
                isEnabled: true,
                isInMyLibrary: true,
                sourceTypeRaw: CollectionSourceType.builtIn.rawValue,
                sortOrder: idx
            )
            context.insert(topic)
        }

        // Từ có IPA rỗng nhưng nằm trong verifiedIPACatalog -> được làm giàu UK/US rõ ràng
        let hospitalWord = VocabularyWord(
            word: "hospital",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "bệnh viện",
            englishDefinition: "A place providing medical treatment.",
            exampleSentence: "The hospital is near the station."
        )
        // Từ có tiến độ sẵn trước tích hợp & từ không nằm trong catalog IPA -> phải giữ nguyên tiến độ & báo "Chưa có phiên âm"
        let unlistedWord = VocabularyWord(
            word: "xyzunlistedphrase example",
            partOfSpeech: "phrase",
            ipa: "",
            vietnameseMeaning: "cụm chưa có IPA",
            englishDefinition: "Example phrase without verified IPA.",
            exampleSentence: "This is an xyzunlistedphrase example."
        )
        unlistedWord.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
        unlistedWord.repetitionLevel = 2
        context.insert(hospitalWord)
        context.insert(unlistedWord)
        try context.save()

        let topicsBefore = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let reports = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: context, now: now)
        try context.save()

        #expect(reports.count == 10)
        #expect(reports.allSatisfy { !$0.skippedMissingCollection })

        let topicsAfter = try context.fetch(FetchDescriptor<VocabularyTopic>())
        #expect(topicsAfter.count == topicsBefore.count)

        let allWords = try context.fetch(FetchDescriptor<VocabularyWord>())
        let pdfWords = allWords.filter { $0.sourceFile == "Huy_Forum_Vocabulary.pdf" }
        #expect(pdfWords.count == 60)
        #expect(pdfWords.allSatisfy { $0.cefrLevel == nil })
        #expect(pdfWords.allSatisfy {
            !$0.word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !$0.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !$0.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        })

        // Chạy lại lần 2 phải idempotent (0 chèn trùng)
        let secondReports = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: context, now: now)
        #expect(secondReports.reduce(0) { $0 + $1.insertedCount } == 0)
        let pdfWordsAfterSecondRun = (try context.fetch(FetchDescriptor<VocabularyWord>()))
            .filter { $0.sourceFile == "Huy_Forum_Vocabulary.pdf" }
        #expect(pdfWordsAfterSecondRun.count == 60)

        // Kiểm tra IPA thật UK/US vs fallback "Chưa có phiên âm" (không tự suy ra từ mặt chữ)
        #expect(hospitalWord.hasBothUKUSIPA == true)
        #expect(hospitalWord.resolvedIPA(for: .uk).text == "/ˈhɒs.pɪ.təl/")
        #expect(hospitalWord.resolvedIPA(for: .us).text == "/ˈhɑː.spɪ.t̬əl/")
        #expect(hospitalWord.ipaSource == "BuiltIn Curated Lexicon (UK/US)")

        #expect(unlistedWord.isMultiWordPhrase == true)
        #expect(unlistedWord.resolvedIPA(for: .us).text == nil)
        #expect(unlistedWord.displayIPAOrPlaceholder(for: .us) == "Chưa có phiên âm")
        #expect(unlistedWord.memoryLevel == .familiar)
        #expect(unlistedWord.repetitionLevel == 2)

        // Kiểm tra Voice resolution & fallback notice khi thiết bị chỉ có en-US cho yêu cầu UK
        let voiceFallback = AudioService.resolveVoice(for: .uk, availableLanguageCodes: ["en-US", "fr-FR"])
        #expect(voiceFallback?.languageCode == "en-US")
        #expect(voiceFallback?.actualAccent == .us)
        #expect(voiceFallback?.isFallback == true)
        #expect(AudioPlaybackKind.inferred(for: "make use of") == .phrase)
        #expect(AudioPlaybackKind.inferred(for: "hospital") == .word)
    }

    @Test("V31.0 T2: Listening modes hide target/IPA before submit, non-audio fallback, deep sentence check & once-only SRS resume guard")
    @MainActor
    func testV31_02_ListeningModesNoIPALeakNonAudioFallbackDeepSentenceAndOnceOnlyResume() throws {
        let word1 = VocabularyWord(
            word: "make use of",
            partOfSpeech: "phrase",
            ipa: "/meɪk juːs ʌv/",
            vietnameseMeaning: "tận dụng",
            englishDefinition: "Use something effectively.",
            exampleSentence: "We should make use of the library resources.",
            exampleTranslation: "Chúng ta nên tận dụng nguồn tài liệu thư viện.",
            ipaUK: "/meɪk juːz əv/",
            ipaUS: "/meɪk juːs ʌv/",
            ipaSource: "Curated PDF Phrase IPA"
        )
        let word2 = VocabularyWord(
            word: "tend to",
            partOfSpeech: "phrase",
            ipa: "/tend tuː/",
            vietnameseMeaning: "có xu hướng",
            englishDefinition: "Usually do something.",
            exampleSentence: "Students tend to study late before exams.",
            exampleTranslation: "Sinh viên có xu hướng học khuya trước kỳ thi."
        )
        let word3 = VocabularyWord(
            word: "have access to",
            partOfSpeech: "phrase",
            ipa: "",
            vietnameseMeaning: "có quyền tiếp cận",
            englishDefinition: "Be able to use or reach something.",
            exampleSentence: "All members have access to the archive.",
            exampleTranslation: "Tất cả thành viên đều có quyền tiếp cận kho lưu trữ."
        )
        let poolWords = [word1, word2, word3]
        let poolMeanings = poolWords.map(\.vietnameseMeaning)
        let poolEnglish = poolWords.map(\.word)

        let listenVariants: [ContextualExerciseMode] = [
            .listeningChooseMeaning,
            .listeningChooseWord,
            .listeningSentenceChooseWord,
            .listeningDictation
        ]
        for variant in listenVariants {
            let item = QuizEngine.makeListeningItem(
                for: word1,
                variant: variant,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: 42
            )
            #expect(item.mode == variant)
            #expect(item.mode.isListening == true)
            #expect(item.mode.hidesTargetAndIPABeforeSubmit == true)
            #expect(!(item.audioPromptText ?? "").isEmpty)
            // Đề bài trước khi nộp không được làm lộ đáp án hay IPA
            #expect(!item.questionDisplay.localizedCaseInsensitiveContains(word1.ipa))
            #expect(!item.questionDisplay.localizedCaseInsensitiveContains(word1.ipaUK ?? "___"))
            if variant != .listeningSentenceChooseWord {
                #expect(!item.questionDisplay.localizedCaseInsensitiveContains(word1.word))
            }

            // Chuyển sang bài không cần âm thanh khi không nghe được
            let fallback = QuizEngine.fallbackNonAudioExercise(
                for: item,
                word: word1,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                seed: 99
            )
            #expect(fallback.mode.isListening == false)
            #expect(fallback.wordID == word1.id)
            #expect(fallback.targetWord == word1.word)
        }

        // Luyện sâu: Nghe gõ + Tự đặt câu
        let deepQueue = QuizEngine.makeDeepPracticeQueue(for: [word1, word2], allPoolWords: poolWords, seed: 11)
        #expect(deepQueue.contains(where: { $0.mode == .listeningDictation }))
        #expect(deepQueue.contains(where: { $0.mode == .deepSentenceBuilder }))
        #expect(QuizEngine.sentenceContainsTargetPhrase("We should make use of this quiet room.", target: "make use of") == true)
        #expect(QuizEngine.sentenceContainsTargetPhrase("I ate breakfast early today.", target: "make use of") == false)

        // Resume snapshot giữ submittedItemIDs & tương thích JSON cũ không có trường submittedItemIDs
        let suiteName = "scrollingo.test.resume.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let sampleItem = deepQueue[0]
        let snapshot = ActiveLearningSessionSnapshot(
            sessionID: UUID(),
            title: "Phiên test",
            modeRaw: "newWords",
            orderedWordIDs: [word1.id, word2.id],
            familiarizationWordIDs: [word1.id],
            familiarizationIndex: 1,
            isInFamiliarizationPhase: false,
            queue: deepQueue,
            initialQueueCount: deepQueue.count,
            currentIndex: 1,
            submittedItemIDs: [sampleItem.id]
        )
        ActiveLearningSessionStore.save(snapshot, defaults: isolatedDefaults)
        let loaded = ActiveLearningSessionStore.load(defaults: isolatedDefaults)
        #expect(loaded?.submittedItemIDs == [sampleItem.id])
        #expect(loaded?.currentIndex == 1)

        // Decode snapshot không có trường submittedItemIDs (tương thích bản cũ)
        let encoded = try JSONEncoder().encode(snapshot)
        var jsonObject = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        jsonObject.removeValue(forKey: "submittedItemIDs")
        let legacyData = try JSONSerialization.data(withJSONObject: jsonObject)
        let decodedLegacy = try JSONDecoder().decode(ActiveLearningSessionSnapshot.self, from: legacyData)
        #expect(decodedLegacy.submittedItemIDs.isEmpty)
    }

    @Test("V31.0 T3: Study reminder deduplication, Screen Time separation, honest auth configuration & multi-account progress isolation")
    @MainActor
    func testV31_03_SplitNotificationsDedupeAndAccountSwitchingPreservesProgress() async throws {
        // 1. Tách nhóm & khử trùng khung giờ nhắc học
        let pref = NotificationPreference(
            isEnabled: true,
            morningEnabled: true,
            morningTimeHour: 8,
            morningTimeMinute: 30,
            middayEnabled: true,
            middayTimeHour: 8,
            middayTimeMinute: 30,
            nightEnabled: true,
            nightTimeHour: 21,
            nightTimeMinute: 0
        )
        let slots = NotificationScheduler.resolvedStudyReminderSlots(for: pref)
        #expect(slots.count == 2)
        #expect(slots.map { "\($0.hour):\($0.minute)" } == ["8:30", "21:0"])

        pref.isEnabled = false
        #expect(NotificationScheduler.resolvedStudyReminderSlots(for: pref).isEmpty)
        #expect(NotificationScheduler.studyReminderIdentifiers.allSatisfy {
            !$0.contains("prewarning") && !$0.contains("shield")
        })

        // 2. Tài khoản: cấu hình thật & cô lập tiến độ theo tài khoản
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let testWord = VocabularyWord(
            word: "affordable",
            partOfSpeech: "adjective",
            ipa: "/əˈfɔːr.də.bəl/",
            vietnameseMeaning: "giá cả phải chăng",
            englishDefinition: "Inexpensive and reasonably priced.",
            exampleSentence: "The apartment is affordable."
        )
        context.insert(testWord)
        try context.save()

        let suiteName = "scrollingo.test.account.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let manager = AccountSessionManager(defaults: isolatedDefaults)
        #expect(AccountSessionManager.isAppleSignInConfigured == false)
        // Google Firebase cấu hình thực từ GoogleService-Info (scrollingo-d0814) -> true khi bật thật, và false khi trỏ plist thiếu
        #expect(AccountSessionManager.isGoogleSignInConfigured == true)
        let missingPlistURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("missing_\(UUID().uuidString).plist")
        #expect(AccountSessionManager.isFirebaseGoogleSignInConfigured(customPlistURL: missingPlistURL) == false)

        let appleResult = await manager.signInWithApple(context: context)
        if case .failure(let err) = appleResult,
           case .providerNotConfigured(let provider, _) = err {
            #expect(provider == "Đăng nhập Apple")
        } else {
            Issue.record("Expected providerNotConfigured for Apple Sign-In without Info.plist flag")
        }

        let googleResult = await manager.signInWithGoogle(context: context, customPlistURL: missingPlistURL)
        if case .failure(let err) = googleResult,
           case .providerNotConfigured(let provider, _) = err {
            #expect(provider == "Đăng nhập Google")
        } else {
            Issue.record("Expected providerNotConfigured for Google Sign-In when plist is missing")
        }

        #if canImport(AuthenticationServices)
        let canceledErr = NSError(domain: ASAuthorizationError.errorDomain, code: ASAuthorizationError.canceled.rawValue)
        #expect(AccountSessionManager.mapAuthorizationError(canceledErr) == .userCancelled)
        #endif
        let offlineErr = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        #expect(AccountSessionManager.mapAuthorizationError(offlineErr) == .networkUnavailable)

        // Tài khoản A tạo từ Khách -> đặt tiến độ Mastered
        let regA = manager.registerEmailAccount(
            email: "userA@example.com",
            password: "Password123!",
            displayName: "User A",
            context: context
        )
        guard case .success = regA else {
            Issue.record("Expected User A registration to succeed")
            return
        }
        testWord.memoryLevelRaw = WordMemoryLevel.mastered.rawValue
        testWord.repetitionLevel = 4
        testWord.correctCount = 7
        try context.save()

        // Tạo tài khoản B khi đang đăng nhập A -> cô lập sạch, không dính tiến độ của A
        let regB = manager.registerEmailAccount(
            email: "userB@example.com",
            password: "Password456!",
            displayName: "User B",
            context: context
        )
        guard case .success = regB else {
            Issue.record("Expected User B registration to succeed")
            return
        }
        #expect(testWord.memoryLevel == .newWord)
        #expect(testWord.repetitionLevel == 0)

        // Đặt tiến độ khác cho B, đăng xuất về Guest, rồi đăng nhập lại A -> khôi phục đúng tiến độ của A
        testWord.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
        testWord.repetitionLevel = 1
        manager.signOut(context: context)
        #expect(manager.currentAccount.provider == .guest)

        let signInA = manager.signInWithEmail(email: "userA@example.com", password: "Password123!", context: context)
        guard case .success(let restoredProfileA) = signInA else {
            Issue.record("Expected User A sign-in to succeed")
            return
        }
        #expect(restoredProfileA.email == "usera@example.com")
        #expect(testWord.memoryLevel == .mastered)
        #expect(testWord.repetitionLevel == 4)
        #expect(testWord.correctCount == 7)

        // Quên mật khẩu báo trung thực giới hạn bản offline
        let resetResult = manager.requestEmailPasswordReset(email: "userA@example.com")
        if case .failure(.providerNotConfigured) = resetResult {
            #expect(true)
        } else {
            Issue.record("Expected honest providerNotConfigured message for password reset without backend")
        }
    }

    @Test("V38.0: Username + Email + Apple Sign-In validation, claim username, password change & strict isolation")
    @MainActor
    func testV38_01_EduPetalInspiredUsernameEmailAndAppleAuthentication() throws {
        // 1. Validation rules
        #expect(ScrollingoAuthValidator.normalizeUsername("  @Minh.Huy_24 ") == "minh.huy_24")
        #expect(ScrollingoAuthValidator.isEmailIdentifier("@minh.huy") == false)
        #expect(ScrollingoAuthValidator.isEmailIdentifier("minh@example.com") == true)
        #expect(ScrollingoAuthValidator.validateUsername("admin") != nil)
        #expect(ScrollingoAuthValidator.validateUsername(".bad") != nil)
        #expect(ScrollingoAuthValidator.validateUsername("a..b") != nil)
        #expect(ScrollingoAuthValidator.validateUsername("ab") != nil)
        #expect(ScrollingoAuthValidator.validateUsername("minh.huy_24") == nil)
        #expect(ScrollingoAuthValidator.maskEmail("minhhuy@gmail.com") == "m***y@gmail.com")

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let word = VocabularyWord(
            word: "resilient",
            partOfSpeech: "Tính từ",
            ipa: "/rɪˈzɪl.jənt/",
            vietnameseMeaning: "kiên cường"
        )
        context.insert(word)
        try context.save()

        let suiteName = "scrollingo.test.auth.v38.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let manager = AccountSessionManager(defaults: isolatedDefaults)

        // 2. Register with username + email + password
        let regResult = manager.registerAccount(
            displayName: "Minh Huy",
            username: "@Minh.Huy",
            email: "minhhuy@example.com",
            password: "Password123!",
            confirmPassword: "Password123!",
            context: context
        )
        guard case .success(let registered) = regResult else {
            Issue.record("Expected registerAccount to succeed")
            return
        }
        #expect(registered.username == "minh.huy")
        #expect(registered.email == "minhhuy@example.com")

        // Duplicate username (case-insensitive) & duplicate email rejected with accurate fieldKey
        if case .failure(let dupUsername) = manager.registerAccount(
            displayName: "Other",
            username: "MINH.HUY",
            email: "other@example.com",
            password: "Password123!",
            confirmPassword: "Password123!",
            context: context
        ) {
            #expect(dupUsername == .usernameAlreadyTaken)
            #expect(dupUsername.fieldKey == .username)
        } else {
            Issue.record("Expected duplicate username rejection")
        }

        // Advance progress on this account
        word.memoryLevelRaw = WordMemoryLevel.mastered.rawValue
        word.repetitionLevel = 4
        try context.save()

        // 3. Sign out -> Sign back in via @username AND via email
        manager.signOut(context: context)
        #expect(manager.currentAccount.provider == .guest)
        #expect(word.memoryLevel == .newWord)

        let loginByUsername = manager.signInWithIdentifier("@Minh.Huy", password: "Password123!", context: context)
        guard case .success(let byUser) = loginByUsername else {
            Issue.record("Expected signInWithIdentifier via @username to succeed")
            return
        }
        #expect(byUser.id == registered.id)
        #expect(word.memoryLevel == .mastered)

        // Change password
        guard case .success = manager.changePassword(
            currentPassword: "Password123!",
            newPassword: "NewPassword456!",
            confirmPassword: "NewPassword456!"
        ) else {
            Issue.record("Expected changePassword to succeed")
            return
        }
        manager.signOut(context: context)
        if case .success = manager.signInWithIdentifier("minh.huy", password: "Password123!", context: context) {
            Issue.record("Expected old password to be rejected after changePassword")
        }
        guard case .success = manager.signInWithIdentifier("minhhuy@example.com", password: "NewPassword456!", context: context) else {
            Issue.record("Expected email login with updated password to succeed")
            return
        }

        // 4. Legacy email account claims @username while keeping progress intact
        let _ = manager.registerEmailAccount(email: "legacy@example.com", password: "LegacyPass99!", displayName: "Legacy", context: context)
        word.memoryLevelRaw = WordMemoryLevel.solid.rawValue
        word.repetitionLevel = 2
        try context.save()

        let claimRes = manager.claimUsernameForEmailAccount(
            email: "legacy@example.com",
            password: "LegacyPass99!",
            username: "legacy.learner",
            context: context
        )
        guard case .success(let claimed) = claimRes else {
            Issue.record("Expected claimUsernameForEmailAccount to succeed")
            return
        }
        #expect(claimed.username == "legacy.learner")
        #expect(claimed.id == "email_legacy@example.com")
        #expect(word.memoryLevel == .solid)

        // 5. Native Apple Sign-In nonce, profile caching & isolation from email account sharing same email
        let nonceDigest = manager.prepareAppleSignInNonce()
        #expect(nonceDigest.count == 64)

        var comps = PersonNameComponents()
        comps.givenName = "Huy"
        comps.familyName = "Nguyen"
        let firstApple = manager.handleAppleSignInCompletion(
            userIdentifier: "001234.apple.sub",
            email: "minhhuy@example.com",
            fullName: comps,
            context: context
        )
        guard case .success(let appleProfile1) = firstApple else {
            Issue.record("Expected first Apple completion to succeed")
            return
        }
        #expect(appleProfile1.id == "apple_001234.apple.sub")
        #expect(appleProfile1.id != registered.id)
        #expect(word.memoryLevel == .newWord)

        // Repeat Apple completion where iOS omits email & fullName -> restores cached profile
        manager.signOut(context: context)
        let secondApple = manager.handleAppleSignInCompletion(
            userIdentifier: "001234.apple.sub",
            email: nil,
            fullName: nil,
            context: context
        )
        guard case .success(let appleProfile2) = secondApple else {
            Issue.record("Expected cached Apple completion to restore profile")
            return
        }
        #expect(appleProfile2.email == "minhhuy@example.com")
        #expect(appleProfile2.displayName == appleProfile1.displayName)
    }

    @Test("V32.0: Offline VerifiedIPALexicon NSDataAsset coverage, zero spelling guesswork, user override protection & PDF translation backfill")
    @MainActor
    func testV32_01_OfflineVerifiedIPALexiconCoverageEnrichmentAndPDFTranslationBackfill() throws {
        // 1. Dataset compiled into bundle and loaded with high real-dictionary coverage
        #expect(VerifiedIPALexicon.entryCount >= 4800)

        // 2. Diverse ForumFlash words + phrases + curated modern terms + PDF placeholders resolve cleanly
        let urbanisation = try #require(VerifiedIPALexicon.lookup(word: "urbanisation", partOfSpeech: "Danh từ"))
        #expect(!urbanisation.uk.isEmpty)
        #expect(!urbanisation.us.isEmpty)

        let entrepreneur = try #require(VerifiedIPALexicon.lookup(word: "entrepreneur", partOfSpeech: "Danh từ"))
        #expect(!entrepreneur.uk.isEmpty && !entrepreneur.us.isEmpty)

        let greenhouse = try #require(VerifiedIPALexicon.lookup(word: "greenhouse gas", partOfSpeech: "Cụm danh từ"))
        #expect(!greenhouse.uk.isEmpty && !greenhouse.us.isEmpty)

        let cyber = try #require(VerifiedIPALexicon.lookup(word: "cybersecurity", partOfSpeech: "Danh từ"))
        #expect(!cyber.uk.isEmpty && !cyber.us.isEmpty)

        let pdfTemplate = try #require(VerifiedIPALexicon.lookup(word: "prefer A to B", partOfSpeech: "Cụm động từ"))
        #expect(pdfTemplate.uk.contains("…") && pdfTemplate.us.contains("…"))

        // Non-existent word MUST NEVER synthesize fake IPA from spelling
        #expect(VerifiedIPALexicon.lookup(word: "zxqplmnotaword", partOfSpeech: "noun") == nil)

        // 3. enrichVerifiedIPAIfMissing populates missing words while preserving user overrides
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let commCol = VocabularyTopic(
            name: "Communication",
            isDefault: true,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.builtIn.rawValue
        )
        context.insert(commCol)

        let csvWord = VocabularyWord(
            word: "rely on",
            partOfSpeech: "Cụm động từ",
            ipa: "",
            vietnameseMeaning: "dựa vào",
            exampleSentence: "Many residents rely on public transport.",
            exampleTranslation: "",
            sourceName: ForumFlashImporter.sourceName,
            sourceFile: "forumflash-technology-digital-life.csv",
            topics: [commCol]
        )
        csvWord.memoryLevelRaw = WordMemoryLevel.solid.rawValue
        csvWord.repetitionLevel = 3

        let userCustomWord = VocabularyWord(
            word: "deforestation",
            partOfSpeech: "Danh từ",
            ipa: "/custom-user-ipa/",
            vietnameseMeaning: "nạn phá rừng",
            isUserCustomized: true,
            ipaUK: "/custom-user-uk/",
            ipaUS: "/custom-user-us/",
            ipaSource: "User Custom"
        )

        let fakeWord = VocabularyWord(
            word: "zxqplmnotaword",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "từ giả định không có trong từ điển"
        )

        context.insert(csvWord)
        context.insert(userCustomWord)
        context.insert(fakeWord)
        try context.save()

        let enrichedCount = SampleVocabularySeeder.enrichVerifiedIPAIfMissing(context: context)
        #expect(enrichedCount >= 1)
        #expect(!(csvWord.ipaUK ?? "").isEmpty)
        #expect(!(csvWord.ipaUS ?? "").isEmpty)
        #expect(!csvWord.ipa.isEmpty)
        #expect(!(csvWord.ipaSource ?? "").isEmpty)

        // User-edited IPA untouched
        #expect(userCustomWord.ipa == "/custom-user-ipa/")
        #expect(userCustomWord.ipaUK == "/custom-user-uk/")
        #expect(userCustomWord.ipaSource == "User Custom")

        // Unknown word stays without fake IPA
        #expect(fakeWord.displayIPAOrPlaceholder(for: .us) == "Chưa có phiên âm")

        // 4. Re-integrating PDF lessons backfills empty exampleTranslation while preserving SRS & original sourceFile
        let reports = SampleVocabularySeeder.ensureAllHuyForumContextualLessonsIntegrated(context: context)
        #expect(!reports.isEmpty)
        #expect(!csvWord.exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        #expect(csvWord.sourceFile == "forumflash-technology-digital-life.csv")
        #expect(csvWord.memoryLevel == .solid)
        #expect(csvWord.repetitionLevel == 3)
    }

    @Test("V39.0: Firebase scrollingo-d0814 config, Google OAuth isolation, readable IPA formatter, word forms & interactive illustrations")
    @MainActor
    func testV39_01_FirebaseAuthConfigGoogleIsolationIPAFormattingAndWordForms() throws {
        // 1. Firebase Config Inspection (scrollingo-d0814)
        let inspected = ScrollingoFirebaseConfigService.shared.inspectConfiguration()
        #expect(inspected.isPlistFound == true)
        #expect(inspected.projectId == "scrollingo-d0814")
        #expect(inspected.plistBundleId == "com.vocabshield.app")
        #expect(inspected.isBundleIdMatched == true)
        #expect(inspected.isSignInEnabled == true)
        #expect(inspected.isGoogleOAuthReady == true)
        #expect(inspected.encodedAppScheme == "app-1-793512267459-ios-10ad0eab846fe8718cdc76")

        // 2. OAuth State CSRF Check & Callback Parsing
        let matchingCallback = URL(string: "https://scrollingo-d0814.firebaseapp.com/__/auth/handler?state=expected123&code=authcode999")!
        try ScrollingoGoogleOAuthService.verifyOAuthState(expectedState: "expected123", callbackURL: matchingCallback)
        let extractedURI = try ScrollingoGoogleOAuthService.extractOAuthRequestURI(from: matchingCallback)
        #expect(extractedURI.contains("code=authcode999"))

        let tamperedCallback = URL(string: "https://scrollingo-d0814.firebaseapp.com/__/auth/handler?state=wrong999&code=authcode999")!
        var caughtMismatch = false
        do {
            try ScrollingoGoogleOAuthService.verifyOAuthState(expectedState: "expected123", callbackURL: tamperedCallback)
        } catch let err as ScrollingoGoogleOAuthError {
            caughtMismatch = (err == .stateMismatch)
        }
        #expect(caughtMismatch == true)

        let parsedProfile = try ScrollingoGoogleOAuthService.parseSignInWithIdpResponse([
            "email": "learner@gmail.com",
            "displayName": "Minh Huy",
            "localId": "uid_abc",
            "rawUserInfo": #"{"sub":"10987654321","email":"learner@gmail.com","name":"Minh Huy"}"#
        ])
        #expect(parsedProfile.googleSubjectId == "10987654321")
        #expect(parsedProfile.email == "learner@gmail.com")
        #expect(parsedProfile.displayName == "Minh Huy")

        // 3. Google <-> Apple <-> Email Strict Progress Isolation
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let sampleWord = VocabularyWord(
            word: "newsagent",
            partOfSpeech: "noun",
            ipa: "/ˈnuːzˌeɪ.dʒənt/",
            vietnameseMeaning: "Sạp báo",
            englishDefinition: "Một cửa hàng chuyên kinh doanh báo chí, tạp chí và các vật phẩm nhỏ thông dụng khác.",
            exampleSentence: "The newsagent also sells snacks and drinks, which is convenient.",
            exampleTranslation: "Sạp báo còn bán cả đồ ăn vặt và nước uống, rất tiện lợi."
        )
        context.insert(sampleWord)
        try context.save()

        let suiteName = "scrollingo.test.v39.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let manager = AccountSessionManager(defaults: isolatedDefaults)
        let googleRes = manager.completeGoogleSignIn(
            googleSubjectId: "10987654321",
            email: "same@example.com",
            displayName: "Google User",
            context: context
        )
        guard case .success(let googleProfile) = googleRes else {
            Issue.record("Expected Google sign-in completion to succeed")
            return
        }
        #expect(googleProfile.id == "google_10987654321")
        sampleWord.memoryLevelRaw = WordMemoryLevel.mastered.rawValue
        sampleWord.correctCount = 9
        try context.save()

        // Same email via Apple MUST create distinct isolated progress
        let appleRes = manager.handleAppleSignInCompletion(
            userIdentifier: "000999.apple",
            email: "same@example.com",
            fullName: nil,
            context: context
        )
        guard case .success(let appleProfile) = appleRes else {
            Issue.record("Expected Apple completion to succeed")
            return
        }
        #expect(appleProfile.id == "apple_000999.apple")
        #expect(sampleWord.memoryLevel == .newWord)
        #expect(sampleWord.correctCount == 0)

        // Switching back to Google restores Google progress
        _ = manager.completeGoogleSignIn(
            googleSubjectId: "10987654321",
            email: "same@example.com",
            displayName: "Google User",
            context: context
        )
        #expect(sampleWord.memoryLevel == .mastered)
        #expect(sampleWord.correctCount == 9)

        // 4. Clean IPA Formatter
        #expect(IPAFormatter.format("//ˈæp.əl//") == "/ˈæp·əl/")
        #expect(IPAFormatter.format("/wˈɪn/") == "/ˈwɪn/")
        #expect(IPAFormatter.format("/ə bɹˈɛθ ˈɒv fɹˈɛʃ ˈeə/") == "/ə ˈbreθ ˈɒv ˈfreʃ ˈeə/")
        #expect(IPAFormatter.format("/ˈɫaɪf/") == "/ˈlaɪf/")
        #expect(IPAFormatter.format("/ˈwɔː.t̬ɚ/") == "/ˈwɔː·tər/")
        #expect(IPAFormatter.format("   ") == "")

        // 5. English Word Form Engine (Noun, Irregular Noun, Uncountable, Regular/Irregular Verb, Adjective)
        let newsagentForms = EnglishWordFormEngine.forms(for: sampleWord)
        #expect(newsagentForms.count == 2)
        #expect(newsagentForms[0].roleTitle == "Singular" && newsagentForms[0].formText == "newsagent" && newsagentForms[0].regularityTag == "[ regular ]")
        #expect(newsagentForms[1].roleTitle == "Plural" && newsagentForms[1].formText == "newsagents" && newsagentForms[1].regularityTag == "[ regular ]")

        let childForms = EnglishWordFormEngine.forms(term: "child", partOfSpeech: "Danh từ")
        #expect(childForms.count == 2 && childForms[1].formText == "children" && childForms[1].regularityTag == "[ irregular ]")

        let uncountableForms = EnglishWordFormEngine.forms(term: "urbanisation", partOfSpeech: "Danh từ", usagePattern: "danh từ không đếm được")
        #expect(uncountableForms.count == 1 && uncountableForms[0].roleTitle == "Uncountable" && uncountableForms[0].regularityTag == "[ uncountable ]")

        let writeVerbForms = EnglishWordFormEngine.forms(term: "write", partOfSpeech: "verb")
        #expect(writeVerbForms.count == 4)
        #expect(writeVerbForms[1].formText == "wrote" && writeVerbForms[2].formText == "written" && writeVerbForms[3].formText == "writing")

        let improveVerbForms = EnglishWordFormEngine.forms(term: "improve", partOfSpeech: "verb")
        #expect(improveVerbForms.count == 4 && improveVerbForms[1].formText == "improved" && improveVerbForms[0].regularityTag == "[ regular ]")

        let efficientAdjForms = EnglishWordFormEngine.forms(term: "efficient", partOfSpeech: "adjective")
        #expect(efficientAdjForms.count == 3 && efficientAdjForms[1].formText == "more efficient" && efficientAdjForms[2].formText == "most efficient")

        let goodAdjForms = EnglishWordFormEngine.forms(term: "good", partOfSpeech: "adjective")
        #expect(goodAdjForms.count == 3 && goodAdjForms[1].formText == "better" && goodAdjForms[2].formText == "best")

        // 6. Illustration Service Preserves Non-Concrete Guard While Covering Newsagent
        #if canImport(UIKit)
        #expect(VocabularyIllustrationService.shared.shouldShowIllustrationCard(for: sampleWord) == true)
        #expect(VocabularyIllustrationService.shared.illustrationImage(for: sampleWord) != nil)
        #endif
        #expect(sampleWord.detailedVietnameseExplanation.contains("báo chí"))
        #expect(sampleWord.displayExampleItems().count == 1)
    }

    @Test("V40.0 Complete per-account isolation preserves collections, custom words, progress, reviews, active session, and preferences")
    @MainActor
    func testV40_01_CompletePerAccountIsolationCollectionsReviewsSessionAndPreferences() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let suiteName = "test.v40.isolation.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        // 1. Lấy collection mặc định đã seed (Daily Life trong Library + Communication ở Explore)
        let seededTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let dailyLife = try #require(seededTopics.first(where: { $0.name == "Daily Life" }))
        let communication = try #require(seededTopics.first(where: { $0.name == "Communication" }))
        #expect(dailyLife.isInMyLibrary == true)
        #expect(communication.isInMyLibrary == false)
        let baseLibraryCount = VocabularyStatisticsService.computeSnapshot(context: context).myLibraryCollectionsCount

        let starterWord = VocabularyWord(
            word: "resilient",
            partOfSpeech: "adjective",
            ipa: "/rɪˈzɪl.jənt/",
            vietnameseMeaning: "kiên cường",
            exampleSentence: "She stays resilient.",
            exampleTranslation: "Cô ấy luôn kiên cường.",
            topics: [dailyLife]
        )
        let exploreWord = VocabularyWord(
            word: "articulate",
            partOfSpeech: "verb",
            ipa: "/ɑːrˈtɪk.jə.leɪt/",
            vietnameseMeaning: "diễn đạt rõ ràng",
            exampleSentence: "Articulate your goals clearly.",
            exampleTranslation: "Hãy diễn đạt mục tiêu rõ ràng.",
            topics: [communication]
        )
        context.insert(starterWord)
        context.insert(exploreWord)
        try context.save()

        let session = AccountSessionManager(defaults: isolatedDefaults)

        // 2. Đăng nhập Account A (Google) và tạo dữ liệu học tập + bộ từ + tùy chọn riêng
        session.completeGoogleSignIn(
            googleSubjectId: "user_a",
            email: "usera@gmail.com",
            displayName: "User A",
            context: context
        )

        CollectionManagementService.addBuiltInCollectionToLibrary(communication, context: context)
        #expect(communication.isInMyLibrary == true)

        let customWordA = VocabularyWord(
            word: "serendipity",
            partOfSpeech: "noun",
            ipa: "/ˌser.ənˈdɪp.ə.ti/",
            vietnameseMeaning: "sự tình cờ may mắn",
            topics: []
        )
        let customColA = VocabularyTopic(
            name: "Bộ tự tạo của A",
            iconName: "star.fill",
            colorHex: "2563EB",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.userCreated.rawValue,
            summaryText: "Bộ từ riêng của A",
            cefrLevelTag: "B2",
            sortOrder: 0,
            createdAt: Date(),
            words: [customWordA]
        )
        customWordA.topics = [customColA]
        context.insert(customWordA)
        context.insert(customColA)

        starterWord.learningStatusRaw = "mastered"
        starterWord.memoryLevelRaw = WordMemoryLevel.mastered.rawValue
        starterWord.learnedAt = Date()
        starterWord.lastReviewedAt = Date()
        starterWord.repetitionLevel = 3
        starterWord.intervalDays = 7
        starterWord.correctCount = 5
        starterWord.isFavorite = true
        starterWord.lapseCount = 2
        starterWord.correctStreak = 4
        starterWord.mcFailCount = 1

        let reviewA = ReviewRecord(
            reviewedAt: Date(),
            resultTypeRaw: "correctFirstTry",
            hintLevelUsed: 0,
            timeTakenSeconds: 1.5,
            userResponse: "resilient",
            stageRaw: "writing",
            attemptNumber: 1,
            sessionTypeRaw: "dailyLearning",
            word: starterWord
        )
        context.insert(reviewA)
        try context.save()

        let activeQueueA = QuizEngine.buildContextualLearningQueue(
            for: [starterWord],
            allPoolWords: [starterWord, exploreWord]
        )
        let activeSessionA = ActiveLearningSessionSnapshot(
            sessionID: UUID(),
            title: "Phiên của A",
            modeRaw: "newWords",
            orderedWordIDs: [starterWord.id],
            familiarizationWordIDs: [],
            familiarizationIndex: 0,
            isInFamiliarizationPhase: false,
            queue: activeQueueA,
            initialQueueCount: activeQueueA.count,
            currentIndex: 0
        )
        ActiveLearningSessionStore.save(activeSessionA, defaults: isolatedDefaults)
        #expect(ActiveLearningSessionStore.load(defaults: isolatedDefaults)?.title == "Phiên của A")
        isolatedDefaults.set(3, forKey: "newWordsPerSessionLimit")
        isolatedDefaults.set("uk", forKey: PronunciationAccent.preferredAccentStorageKey)

        let statsA = VocabularyStatisticsService.computeSnapshot(context: context)
        #expect(statsA.learnedTotalCount == 1)
        #expect(statsA.todayReviewedCount == 1)
        #expect(statsA.currentStreakDays >= 1)
        #expect(statsA.userCollectionsCount == 1)
        #expect(statsA.myLibraryCollectionsCount == baseLibraryCount + 2)

        // 3. Chuyển sang Account B (Apple) hoàn toàn mới -> phải sạch hoàn toàn
        session.handleAppleSignInCompletion(
            userIdentifier: "user_b.apple",
            email: "userb@privaterelay.appleid.com",
            fullName: nil,
            context: context
        )

        let statsB = VocabularyStatisticsService.computeSnapshot(context: context)
        #expect(statsB.learnedTotalCount == 0)
        #expect(statsB.todayReviewedCount == 0)
        #expect(statsB.currentStreakDays == 0)
        #expect(statsB.userCollectionsCount == 0)
        #expect(statsB.myLibraryCollectionsCount == baseLibraryCount)

        let topicsOnB = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let wordsOnB = try context.fetch(FetchDescriptor<VocabularyWord>())
        let reviewsOnB = try context.fetch(FetchDescriptor<ReviewRecord>())
        #expect(topicsOnB.contains(where: { $0.name == "Communication" && $0.isInMyLibrary == false }))
        #expect(!topicsOnB.contains(where: { $0.name == "Bộ tự tạo của A" }))
        #expect(!wordsOnB.contains(where: { $0.word == "serendipity" }))
        #expect(reviewsOnB.isEmpty)
        #expect(starterWord.learningStatusRaw == "new")
        #expect(starterWord.memoryLevelRaw == WordMemoryLevel.newWord.rawValue)
        #expect(starterWord.isFavorite == false)
        #expect((starterWord.lapseCount ?? 0) == 0)
        #expect((starterWord.correctStreak ?? 0) == 0)
        #expect(ActiveLearningSessionStore.load(defaults: isolatedDefaults) == nil)
        #expect(isolatedDefaults.integer(forKey: "newWordsPerSessionLimit") == 5)
        #expect(isolatedDefaults.string(forKey: PronunciationAccent.preferredAccentStorageKey) == "us")

        // Tạo bộ từ riêng & tùy chọn riêng trên Account B để kiểm tra không rò rỉ sang Guest/C/A
        let customWordB = VocabularyWord(
            word: "ephemeral",
            partOfSpeech: "adjective",
            ipa: "/ɪˈfem.ər.əl/",
            vietnameseMeaning: "phù du",
            topics: []
        )
        let customColB = VocabularyTopic(
            name: "Bộ của B",
            iconName: "moon.stars.fill",
            colorHex: "7C3AED",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.userCreated.rawValue,
            summaryText: "Bộ từ riêng của B",
            cefrLevelTag: "C1",
            sortOrder: 0,
            createdAt: Date(),
            words: [customWordB]
        )
        customWordB.topics = [customColB]
        context.insert(customWordB)
        context.insert(customColB)
        try context.save()
        isolatedDefaults.set(8, forKey: "newWordsPerSessionLimit")

        // 4. Đăng xuất về Khách -> không giữ bộ từ của B
        session.signOut(context: context)
        let topicsOnGuest = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let wordsOnGuest = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(!topicsOnGuest.contains(where: { $0.name == "Bộ của B" }))
        #expect(!wordsOnGuest.contains(where: { $0.word == "ephemeral" }))
        #expect(isolatedDefaults.integer(forKey: "newWordsPerSessionLimit") == 5)

        // Tạo Account C (Email / @username) mới -> phải sạch hoàn toàn
        let regResult = session.registerAccount(
            displayName: "User C",
            username: "userc",
            email: "userc@example.com",
            password: "Password123!",
            confirmPassword: "Password123!",
            context: context
        )
        #expect((try? regResult.get()) != nil)
        let statsC = VocabularyStatisticsService.computeSnapshot(context: context)
        #expect(statsC.learnedTotalCount == 0)
        #expect(statsC.userCollectionsCount == 0)
        #expect(statsC.myLibraryCollectionsCount == baseLibraryCount)

        // 5. Quay lại Account A -> toàn bộ workspace của A được khôi phục nguyên vẹn, không dính dữ liệu của B
        session.completeGoogleSignIn(
            googleSubjectId: "user_a",
            email: "usera@gmail.com",
            displayName: "User A",
            context: context
        )

        let statsARestored = VocabularyStatisticsService.computeSnapshot(context: context)
        #expect(statsARestored.learnedTotalCount == 1)
        #expect(statsARestored.todayReviewedCount == 1)
        #expect(statsARestored.currentStreakDays >= 1)
        #expect(statsARestored.userCollectionsCount == 1)
        #expect(statsARestored.myLibraryCollectionsCount == baseLibraryCount + 2)

        let topicsOnA = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let wordsOnA = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(topicsOnA.contains(where: { $0.name == "Communication" && $0.isInMyLibrary == true }))
        #expect(topicsOnA.contains(where: { $0.name == "Bộ tự tạo của A" }))
        #expect(!topicsOnA.contains(where: { $0.name == "Bộ của B" }))
        #expect(wordsOnA.contains(where: { $0.word == "serendipity" }))
        #expect(!wordsOnA.contains(where: { $0.word == "ephemeral" }))

        let restoredStarterWord = try #require(wordsOnA.first(where: { $0.id == starterWord.id }))
        #expect(restoredStarterWord.learningStatusRaw == "mastered")
        #expect(restoredStarterWord.memoryLevelRaw == WordMemoryLevel.mastered.rawValue)
        #expect(restoredStarterWord.isFavorite == true)
        #expect((restoredStarterWord.lapseCount ?? 0) == 2)
        #expect((restoredStarterWord.correctStreak ?? 0) == 4)
        #expect((restoredStarterWord.mcFailCount ?? 0) == 1)

        #expect(ActiveLearningSessionStore.load(defaults: isolatedDefaults)?.title == "Phiên của A")
        #expect(isolatedDefaults.integer(forKey: "newWordsPerSessionLimit") == 3)
        #expect(isolatedDefaults.string(forKey: PronunciationAccent.preferredAccentStorageKey) == "uk")
    }

    @Test("V41.0: Bundled quiz_correct.wav & quiz_incorrect.wav format, non-overlapping speech guard, missing asset resilience & soundEffectsEnabled toggle")
    @MainActor
    func testV41_01_SoundEffectsSynthesisToggleAndAutoSpeakNewWordDefaults() throws {
        // 1. Kiểm tra hai file bundle quiz_correct.wav và quiz_incorrect.wav (WAV PCM 16-bit, mono, 44.1 kHz, thời lượng 0.20s-0.35s)
        let correctURL = try #require(AudioService.bundledSoundEffectURL(for: .correct))
        let incorrectURL = try #require(AudioService.bundledSoundEffectURL(for: .incorrect))
        #expect(correctURL.lastPathComponent == "quiz_correct.wav")
        #expect(incorrectURL.lastPathComponent == "quiz_incorrect.wav")

        let correctWav = try #require(AudioService.loadBundledSoundEffectData(for: .correct))
        let incorrectWav = try #require(AudioService.loadBundledSoundEffectData(for: .incorrect))
        #expect(correctWav != incorrectWav)

        for wav in [correctWav, incorrectWav] {
            #expect(wav.count > 44)
            #expect(String(data: wav.prefix(4), encoding: .ascii) == "RIFF")
            #expect(String(data: wav.subdata(in: 8..<12), encoding: .ascii) == "WAVE")
            let audioFormat = wav.subdata(in: 20..<22).withUnsafeBytes { $0.load(as: UInt16.self).littleEndian }
            let channels = wav.subdata(in: 22..<24).withUnsafeBytes { $0.load(as: UInt16.self).littleEndian }
            let sampleRate = wav.subdata(in: 24..<28).withUnsafeBytes { $0.load(as: UInt32.self).littleEndian }
            let bitsPerSample = wav.subdata(in: 34..<36).withUnsafeBytes { $0.load(as: UInt16.self).littleEndian }
            let dataBytes = wav.subdata(in: 40..<44).withUnsafeBytes { $0.load(as: UInt32.self).littleEndian }
            #expect(audioFormat == 1) // PCM
            #expect(channels == 1)    // Mono
            #expect(sampleRate == 44100)
            #expect(bitsPerSample == 16)
            let durationSeconds = Double(dataBytes) / Double(sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8))
            #expect(durationSeconds >= 0.20 && durationSeconds <= 0.35)
        }

        // 2. Kiểm tra bật/tắt soundEffectsEnabled, không cắt ngang/phát đè khi đang đọc từ, và fallback an toàn khi thiếu asset
        let suiteName = "test.v41.audio.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let audio = AudioService.shared
        audio.stop()
        audio.isSimulatingSpeechPlayback = false

        #expect(audio.playSoundEffect(.correct, defaults: isolatedDefaults) == true)
        #expect(audio.lastPlayedSoundEffect == .correct)

        #expect(audio.playSoundEffect(.incorrect, defaults: isolatedDefaults) == true)
        #expect(audio.lastPlayedSoundEffect == .incorrect)

        // Khi đang phát âm từ/câu hỏi, hiệu ứng âm thanh không được cắt ngang hay phát đè
        audio.isSimulatingSpeechPlayback = true
        #expect(audio.playSoundEffect(.correct, defaults: isolatedDefaults) == false)
        audio.isSimulatingSpeechPlayback = false

        // Khi thiếu asset (bundle rỗng), trả về false an toàn mà không crash
        let emptyBundleDir = FileManager.default.temporaryDirectory.appendingPathComponent("empty_bundle_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: emptyBundleDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: emptyBundleDir) }
        if let emptyBundle = Bundle(url: emptyBundleDir) {
            #expect(audio.playSoundEffect(.correct, defaults: isolatedDefaults, bundle: emptyBundle) == false)
            #expect(audio.playSoundEffect(.incorrect, defaults: isolatedDefaults, bundle: emptyBundle) == false)
        }

        // Tắt cài đặt âm thanh hiệu ứng
        isolatedDefaults.set(false, forKey: AudioService.soundEffectsStorageKey)
        #expect(audio.playSoundEffect(.correct, defaults: isolatedDefaults) == false)
        #expect(audio.lastPlayedSoundEffect == .incorrect)

        // 3. Kiểm tra mặc định autoSpeakNewWord & soundEffectsEnabled trong AccountPreferencesSnapshot + cách ly theo tài khoản
        #expect(AccountPreferencesSnapshot.cleanDefaults.autoSpeakNewWord == true)
        #expect(AccountPreferencesSnapshot.cleanDefaults.soundEffectsEnabled == true)

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let session = AccountSessionManager(defaults: isolatedDefaults)

        session.completeGoogleSignIn(
            googleSubjectId: "v41_a",
            email: "v41a@gmail.com",
            displayName: "V41 A",
            context: context
        )
        isolatedDefaults.set(false, forKey: AudioService.soundEffectsStorageKey)
        isolatedDefaults.set(false, forKey: AudioService.autoSpeakNewWordStorageKey)

        session.completeGoogleSignIn(
            googleSubjectId: "v41_b",
            email: "v41b@gmail.com",
            displayName: "V41 B",
            context: context
        )
        #expect((isolatedDefaults.object(forKey: AudioService.soundEffectsStorageKey) as? Bool) == true)
        #expect((isolatedDefaults.object(forKey: AudioService.autoSpeakNewWordStorageKey) as? Bool) == true)

        session.completeGoogleSignIn(
            googleSubjectId: "v41_a",
            email: "v41a@gmail.com",
            displayName: "V41 A",
            context: context
        )
        #expect((isolatedDefaults.object(forKey: AudioService.soundEffectsStorageKey) as? Bool) == false)
        #expect((isolatedDefaults.object(forKey: AudioService.autoSpeakNewWordStorageKey) as? Bool) == false)
    }

    @Test("V42.0: Short 3-step Onboarding store, 5-step Guided Tour replay across tabs, Notification Orange Cat logo attachment & per-account AvatarStorageService isolation")
    @MainActor
    func testV42_01_OnboardingGuidedTourReplayNotificationLogoAndPerAccountAvatarStorage() throws {
        let suiteName = "test.v42.suite.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        // 1. Onboarding 3 bước theo từng tài khoản (ownerId) + Replay từ Cài đặt
        let onboardingStore = ScrollingoOnboardingStore(userDefaults: isolatedDefaults)
        #expect(onboardingStore.onboardingStatus(for: "user_a") == .notStarted)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "user_a", hasExistingAccountData: false) == true)
        #expect(onboardingStore.isPresentingAutoOnboarding == true)

        onboardingStore.completeOnboarding(for: "user_a", isReplay: false)
        #expect(onboardingStore.onboardingStatus(for: "user_a") == .completed)
        #expect(onboardingStore.isPresentingAnyOnboarding == false)

        // Xem lại (Replay) từ Cài đặt rồi đóng không được làm mất trạng thái .completed
        onboardingStore.requestOnboardingReplay()
        #expect(onboardingStore.isPresentingReplayOnboarding == true)
        onboardingStore.skipOnboarding(for: "user_a", isReplay: true)
        #expect(onboardingStore.onboardingStatus(for: "user_a") == .completed)
        #expect(onboardingStore.isPresentingAnyOnboarding == false)

        // Tài khoản đã có dữ liệu học tập tự động bypass Onboarding
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "user_existing", hasExistingAccountData: true) == false)
        #expect(onboardingStore.onboardingStatus(for: "user_existing") == .existingUserBypassed)

        // 2. Guided Tour 5 bước nhảy qua các tab thật (.home -> .limits -> .settings) & xem lại trong Cài đặt
        let tour = GuidedTourController(userDefaults: isolatedDefaults, onboardingStore: onboardingStore)
        #expect(tour.steps.count == 5)
        #expect(tour.status(for: "user_a") == .notStarted)

        tour.startOverviewTour(for: "user_a", startingAt: .homeHeroOverview, isReplay: false)
        #expect(tour.isRunning == true)
        #expect(tour.currentStep?.primaryTarget == .homeHeroOverview)
        #expect(tour.requestedTab == .home)

        tour.advanceStep() // Bước 2/5: homeStudyActions (.home)
        #expect(tour.currentStep?.primaryTarget == .homeStudyActions)
        #expect(tour.requestedTab == .home)

        tour.advanceStep() // Bước 3/5: homeCollectionsToolbar (.home)
        #expect(tour.currentStep?.primaryTarget == .homeCollectionsToolbar)
        #expect(tour.requestedTab == .home)

        tour.advanceStep() // Bước 4/5: limitsFocusShield (.limits)
        #expect(tour.currentStep?.primaryTarget == .limitsFocusShield)
        #expect(tour.requestedTab == .limits)

        tour.previousStep() // Quay lại Bước 3/5 (.home)
        #expect(tour.currentStep?.primaryTarget == .homeCollectionsToolbar)
        #expect(tour.requestedTab == .home)

        tour.advanceStep() // Bước 4/5 (.limits)
        tour.advanceStep() // Bước 5/5: settingsReplayGuide (.settings)
        #expect(tour.currentStep?.primaryTarget == .settingsReplayGuide)
        #expect(tour.requestedTab == .settings)
        #expect(tour.isLastStep == true)

        tour.advanceStep() // Hoàn tất tour
        #expect(tour.isRunning == false)
        #expect(tour.status(for: "user_a") == .completed)

        // Replay tour từ Cài đặt rồi bấm Bỏ qua không ghi đè trạng thái .completed
        tour.startOverviewTour(for: "user_a", startingAt: .homeHeroOverview, isReplay: true)
        #expect(tour.isRunning == true)
        tour.skipTour()
        #expect(tour.isRunning == false)
        #expect(tour.status(for: "user_a") == .completed)

        // 3. Kiểm tra logo Mèo Cam mới cho Thông báo & Shield
        #if canImport(UIKit)
        let catLogo = ScrollingoBrandIconRenderer.makeOrangeCatLogoImage(size: CGSize(width: 128, height: 128))
        let pngData = try #require(catLogo.pngData())
        #expect(pngData.count > 1_000)

        let logoFileURL = try #require(ScrollingoBrandIconRenderer.makeNotificationLogoFileURL(uniqueSuffix: "unit_test"))
        #expect(FileManager.default.fileExists(atPath: logoFileURL.path) == true)
        try? FileManager.default.removeItem(at: logoFileURL)

        // 4. Kiểm tra AvatarStorageService cô lập theo từng tài khoản (ownerId), cắt vuông 512x512 & dọn file cũ
        let avatarService = AvatarStorageService(defaults: isolatedDefaults)
        for preset in ScrollingoAvatarPreset.allCases {
            let img = AvatarStorageService.renderPresetAvatarImage(preset, size: 128)
            #expect(img.size.width == 128 && img.size.height == 128)
        }

        let pathA1 = try avatarService.savePresetAvatar(.catCobalt, ownerId: "user_a")
        #expect(pathA1.hasPrefix("user_a/avatar_"))
        #expect(avatarService.avatarPath(for: "user_a") == pathA1)
        #expect(avatarService.avatarFileExists(named: pathA1, ownerId: "user_a") == true)

        // Cô lập quyền sở hữu: user_b không được đọc hoặc xóa avatar của user_a
        #expect(avatarService.loadAvatar(named: pathA1, ownerId: "user_b") == nil)
        avatarService.deleteAvatar(named: pathA1, ownerId: "user_b")
        #expect(avatarService.avatarFileExists(named: pathA1, ownerId: "user_a") == true)

        let loadedA1 = try #require(avatarService.loadAvatar(named: pathA1, ownerId: "user_a"))
        #expect(loadedA1.size.width == 512 && loadedA1.size.height == 512)

        // Khi lưu ảnh mới cho user_a, ảnh cũ pathA1 tự động được dọn sạch
        let pathA2 = try avatarService.savePresetAvatar(.crownRoyal, ownerId: "user_a", oldAvatarPath: pathA1)
        #expect(pathA2 != pathA1)
        #expect(avatarService.avatarFileExists(named: pathA1, ownerId: "user_a") == false)
        #expect(avatarService.avatarFileExists(named: pathA2, ownerId: "user_a") == true)

        // Xóa avatar của user_a
        avatarService.deleteAvatar(named: pathA2, ownerId: "user_a")
        #expect(avatarService.avatarFileExists(named: pathA2, ownerId: "user_a") == false)
        #expect(avatarService.avatarPath(for: "user_a") == nil)
        #endif
    }

    @Test("V42.0 T2: First-time Onboarding auto-shows despite seeded sample learned words, respects test flags, recovers false bypasses & isolates per account")
    @MainActor
    func testV42_02_FirstTimeOnboardingAutoEligibilityWithSeededSampleWords() throws {
        let suiteName = "test.v42.firsttime.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: context)
        SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: context)

        // 20 từ mẫu chứa 10 từ có sẵn learningStatus != "new", nhưng chưa có ReviewRecord nào do người dùng học thật
        let seededSnapshot = VocabularyStatisticsService.computeSnapshot(context: context)
        #expect(seededSnapshot.learnedTotalCount > 0)
        #expect(ScrollingoOnboardingStore.hasRealUserLearningActivity(in: context, defaults: isolatedDefaults) == false)

        let onboardingStore = ScrollingoOnboardingStore(userDefaults: isolatedDefaults)

        // 1. Người lần đầu mở app phải thấy Onboarding ngay cả khi từ mẫu đã seed sẵn
        #expect(onboardingStore.shouldExpectFirstTimeOnboarding(for: "guest_local", hasExistingAccountData: false) == true)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "guest_local", hasExistingAccountData: false) == true)
        #expect(onboardingStore.isPresentingAutoOnboarding == true)

        // 2. Test launch bị chặn auto-onboarding nhưng KHÔNG ghi đè .existingUserBypassed
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "user_test_flag", hasExistingAccountData: false, isTestLaunch: true) == false)
        #expect(onboardingStore.onboardingStatus(for: "user_test_flag") == .notStarted)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "user_test_flag", hasExistingAccountData: false, isTestLaunch: false) == true)

        // 3. Phục hồi người dùng từng bị bypass nhầm từ bản V42.0 đầu (chưa có cờ v2_evaluated)
        isolatedDefaults.set(OnboardingStatus.existingUserBypassed.rawValue, forKey: "scrollingo.onboarding.status.guest_legacy")
        #expect(onboardingStore.shouldExpectFirstTimeOnboarding(for: "guest_legacy", hasExistingAccountData: false) == true)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "guest_legacy", hasExistingAccountData: false) == true)

        // Sau khi đánh giá v2 nếu người dùng thực sự có hoạt động học -> giữ nguyên bypass
        isolatedDefaults.set(OnboardingStatus.existingUserBypassed.rawValue, forKey: "scrollingo.onboarding.status.existing_v1_real")
        #expect(onboardingStore.shouldExpectFirstTimeOnboarding(for: "existing_v1_real", hasExistingAccountData: true) == false)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "existing_v1_real", hasExistingAccountData: true) == false)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "existing_v1_real", hasExistingAccountData: false) == false)

        // 4. Sau khi guest_local hoàn tất Onboarding -> không tự hiện lại cho guest_local, nhưng tài khoản mới vẫn tự hiện
        onboardingStore.completeOnboarding(for: "guest_local", isReplay: false)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "guest_local", hasExistingAccountData: false) == false)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "account_new", hasExistingAccountData: false) == true)

        // 5. Khi người dùng có lượt ôn tập ReviewRecord thật -> hasRealUserLearningActivity == true và tài khoản mới có dữ liệu sẽ bypass
        let firstWord = try #require(try context.fetch(FetchDescriptor<VocabularyWord>()).first)
        _ = SRSEngine().applyLearningAttempt(
            to: firstWord,
            exerciseKind: .recallTyping,
            result: .correctFirstTry,
            at: Date(),
            sessionID: UUID()
        )
        try context.save()
        #expect(ScrollingoOnboardingStore.hasRealUserLearningActivity(in: context, defaults: isolatedDefaults) == true)
        #expect(onboardingStore.shouldExpectFirstTimeOnboarding(for: "user_real_active", hasExistingAccountData: true) == false)
        #expect(onboardingStore.evaluateInitialEligibility(ownerId: "user_real_active", hasExistingAccountData: true) == false)
        #expect(onboardingStore.onboardingStatus(for: "user_real_active") == .existingUserBypassed)
    }

    @Test("V43.0: Release readiness — clean sample seed (0 learned/0 streak), permanent account deletion, PrivacyInfo.xcprivacy & Shield Cobalt+Green branding")
    @MainActor
    func testV43_01_ReleaseReadinessCleanSeedAccountDeletionPrivacyAndShieldBranding() async throws {
        // 1. Khởi tạo từ mẫu sạch cho người dùng mới -> 20 từ đều ở mức Mới, 0 từ đã học, 0 streak
        let dbClean = DatabaseService(inMemory: true)
        let cleanContext = dbClean.mainContext
        SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: cleanContext)
        let inserted = SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: cleanContext, preserveSampleProgress: false)
        #expect(inserted == 20)

        let seededWords = try cleanContext.fetch(FetchDescriptor<VocabularyWord>())
        #expect(seededWords.count >= 20)
        #expect(seededWords.allSatisfy { $0.memoryLevel == .newWord && $0.repetitionLevel == 0 })

        let cleanSnapshot = VocabularyStatisticsService.computeSnapshot(context: cleanContext)
        #expect(cleanSnapshot.learnedTotalCount == 0)
        #expect(cleanSnapshot.currentStreakDays == 0)

        // 2. Xóa tài khoản vĩnh viễn (Guideline 5.1.1(v)) xóa sạch thông tin đăng nhập, avatar, snapshot, onboarding/tour & trả về Guest sạch
        let suiteName = "test.v43.delete.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let session = AccountSessionManager(defaults: isolatedDefaults)
        let avatarService = AvatarStorageService(defaults: isolatedDefaults)

        // Khách không thể xóa tài khoản
        let guestDelete = await session.deleteActiveAccount(context: cleanContext, avatarService: avatarService)
        if case .success = guestDelete {
            Issue.record("Guest account deletion must fail")
        }

        let regResult = session.registerAccount(
            displayName: "User V43",
            username: "v43delete",
            email: "v43delete@example.com",
            password: "Password123!",
            confirmPassword: "Password123!",
            context: cleanContext
        )
        let createdProfile = try regResult.get()
        defer { avatarService.deleteAllAvatars(for: createdProfile.id) }

        let customTopic = VocabularyTopic(
            name: "Bộ riêng sắp xóa",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true,
            sourceTypeRaw: CollectionSourceType.userCreated.rawValue
        )
        let customWord = VocabularyWord(
            word: "ephemerality",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "tính phù du",
            topics: [customTopic]
        )
        customTopic.words = [customWord]
        cleanContext.insert(customTopic)
        cleanContext.insert(customWord)
        _ = SRSEngine().applyLearningAttempt(to: customWord, exerciseKind: .recallTyping, result: .correctFirstTry, at: Date(), sessionID: UUID())
        try cleanContext.save()

        #if canImport(UIKit)
        let avatarPath = try avatarService.savePresetAvatar(.catCobalt, ownerId: createdProfile.id)
        #expect(avatarService.avatarFileExists(named: avatarPath, ownerId: createdProfile.id) == true)
        #endif
        isolatedDefaults.set(OnboardingStatus.completed.rawValue, forKey: "scrollingo.onboarding.status.\(createdProfile.id)")
        isolatedDefaults.set(true, forKey: "scrollingo.onboarding.v2_evaluated.\(createdProfile.id)")
        isolatedDefaults.set(GuidedTourStatus.completed.rawValue, forKey: "scrollingo.tour.status.\(createdProfile.id)")

        let deleteResult = await session.deleteActiveAccount(context: cleanContext, avatarService: avatarService)
        #expect((try? deleteResult.get()) != nil)

        #expect(session.currentAccount.provider == .guest)
        #expect(session.currentAccount.id == "guest_local")
        #expect(!session.rememberedAccounts.contains(where: { $0.id == createdProfile.id }))
        #expect(isolatedDefaults.data(forKey: "scrollingo_account_workspace_v2_\(createdProfile.id)") == nil)
        #expect(isolatedDefaults.string(forKey: "scrollingo.onboarding.status.\(createdProfile.id)") == nil)
        #expect(isolatedDefaults.string(forKey: "scrollingo.tour.status.\(createdProfile.id)") == nil)
        #if canImport(UIKit)
        #expect(avatarService.avatarPath(for: createdProfile.id) == nil)
        #expect(avatarService.avatarFileExists(named: avatarPath, ownerId: createdProfile.id) == false)
        #endif

        let signInAfterDelete = session.signInWithIdentifier("v43delete@example.com", password: "Password123!", context: cleanContext)
        if case .success = signInAfterDelete {
            Issue.record("Deleted account must no longer be able to sign in")
        }
        let usernameSignInAfterDelete = session.signInWithIdentifier("@v43delete", password: "Password123!", context: cleanContext)
        if case .success = usernameSignInAfterDelete {
            Issue.record("Deleted username must no longer be able to sign in")
        }
        let guestTopics = try cleanContext.fetch(FetchDescriptor<VocabularyTopic>())
        #expect(!guestTopics.contains(where: { $0.name == "Bộ riêng sắp xóa" }))
        #expect((try cleanContext.fetch(FetchDescriptor<ReviewRecord>())).isEmpty)

        // 3. Kiểm tra PrivacyInfo.xcprivacy đóng gói trong app bundle & khai báo đúng mã UserDefaults/AppGroup + CollectedDataTypes
        let privacyURL = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let privacyData = try Data(contentsOf: privacyURL)
        let rawPlist = try PropertyListSerialization.propertyList(from: privacyData, format: nil)
        let manifest = try #require(rawPlist as? [String: Any])
        #expect((manifest["NSPrivacyTracking"] as? Bool) == false)

        let apiTypes = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let userDefaultsEntry = try #require(apiTypes.first(where: { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryUserDefaults" }))
        let udReasons = try #require(userDefaultsEntry["NSPrivacyAccessedAPITypeReasons"] as? [String])
        #expect(udReasons.contains("CA92.1"))
        #expect(udReasons.contains("1C8F.1"))
        let fileTS = try #require(apiTypes.first(where: { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryFileTimestamp" }))
        let tsReasons = try #require(fileTS["NSPrivacyAccessedAPITypeReasons"] as? [String])
        #expect(tsReasons.contains("C617.1"))

        let collected = try #require(manifest["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        let collectedNames = Set(collected.compactMap { $0["NSPrivacyCollectedDataType"] as? String })
        #expect(collectedNames == Set([
            "NSPrivacyCollectedDataTypeEmailAddress",
            "NSPrivacyCollectedDataTypeName",
            "NSPrivacyCollectedDataTypeUserID",
            "NSPrivacyCollectedDataTypePhotosorVideos",
            "NSPrivacyCollectedDataTypeOtherUserContent",
            "NSPrivacyCollectedDataTypeProductInteraction"
        ]))
        #expect(collected.allSatisfy { ($0["NSPrivacyCollectedDataTypeTracking"] as? Bool) == false })

        // 4. Kiểm tra ShieldConfigurationExtension dùng màu Prep Blue Cobalt + nút Xanh lá Duolingo & không fallback cứng "TikTok"
        #if canImport(ManagedSettingsUI) && canImport(UIKit)
        let shieldConfig = ScrollingoShieldConfigurationDataSource().buildShieldConfiguration(appName: "ứng dụng này")
        #expect(shieldConfig.icon != nil)
        #expect(shieldConfig.title?.text == "Scrollingo — ĐẾN GIỜ HỌC RỒI!")
        #expect(shieldConfig.primaryButtonLabel?.text == "Bắt đầu học")

        let bgColor = try #require(shieldConfig.backgroundColor)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        #expect(bgColor.getRed(&r, green: &g, blue: &b, alpha: &a))
        #expect(Int(round(r * 255)) == 19 && Int(round(g * 255)) == 52 && Int(round(b * 255)) == 122)

        let ctaColor = try #require(shieldConfig.primaryButtonBackgroundColor)
        #expect(ctaColor.getRed(&r, green: &g, blue: &b, alpha: &a))
        #expect(Int(round(r * 255)) == 88 && Int(round(g * 255)) == 204 && Int(round(b * 255)) == 2)
        #endif
    }

    @Test("V44.0: Daily Goal (5/10/15), Streak Freeze idempotency, QuickAudioReviewEngine priority, Widget App Group store & Cloud Sync merge/backup")
    @MainActor
    func testV44_01_DailyGoalStreakFreezeQuickAudioWidgetPayloadAndCloudSyncMerge() async throws {
        let suiteName = "test.v44.suite.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        // 1. Daily Goal & Streak Freeze (giữ chuỗi khi lỡ 1 ngày, idempotent, đứt chuỗi khi lỡ >= 2 ngày, cô lập tài khoản)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: isolatedDefaults) == 5)
        DailyGoalAndStreakService.setDailyWordGoal(10, defaults: isolatedDefaults)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: isolatedDefaults) == 10)
        DailyGoalAndStreakService.setDailyWordGoal(99, defaults: isolatedDefaults)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: isolatedDefaults) == 5)

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let todayStart = cal.startOfDay(for: Date(timeIntervalSince1970: 1_768_000_000))
        let dayMinus2 = try #require(cal.date(byAdding: .day, value: -2, to: todayStart))
        let dayMinus3 = try #require(cal.date(byAdding: .day, value: -3, to: todayStart))

        // Lỡ hôm qua (-1) nhưng có học -2 và -3 -> dùng 1 Freeze token (2 -> 1), chuỗi giữ ở 2
        let freeze1 = DailyGoalAndStreakService.evaluateStreakWithFreeze(
            activeStudyDays: [dayMinus2, dayMinus3],
            todayStart: todayStart,
            calendar: cal,
            defaults: isolatedDefaults
        )
        #expect(freeze1.streak == 2)
        #expect(freeze1.isProtectedToday == true)
        #expect(freeze1.tokensRemaining == 1)

        // Gọi lại trong cùng ngày -> hoàn toàn idempotent, không trừ thêm token
        let freezeRepeat = DailyGoalAndStreakService.evaluateStreakWithFreeze(
            activeStudyDays: [dayMinus2, dayMinus3],
            todayStart: todayStart,
            calendar: cal,
            defaults: isolatedDefaults
        )
        #expect(freezeRepeat.streak == 2)
        #expect(freezeRepeat.tokensRemaining == 1)

        // Lỡ 2 ngày liên tiếp trên suite mới -> đứt chuỗi (0) và không đốt token vô ích
        let suite2Name = "test.v44.freeze2.\(UUID().uuidString)"
        let defaults2 = try #require(UserDefaults(suiteName: suite2Name))
        defer { defaults2.removePersistentDomain(forName: suite2Name) }
        let dayMinus4 = try #require(cal.date(byAdding: .day, value: -4, to: todayStart))
        let broken = DailyGoalAndStreakService.evaluateStreakWithFreeze(
            activeStudyDays: [dayMinus3, dayMinus4],
            todayStart: todayStart,
            calendar: cal,
            defaults: defaults2
        )
        #expect(broken.streak == 0)
        #expect(broken.isProtectedToday == false)
        #expect(broken.tokensRemaining == 2)

        // Cô lập Daily Goal giữa Account A & B
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let session = AccountSessionManager(defaults: isolatedDefaults)
        session.completeGoogleSignIn(googleSubjectId: "v44_a", email: "v44a@gmail.com", displayName: "V44 A", context: context)
        DailyGoalAndStreakService.setDailyWordGoal(15, defaults: isolatedDefaults)
        session.completeGoogleSignIn(googleSubjectId: "v44_b", email: "v44b@gmail.com", displayName: "V44 B", context: context)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: isolatedDefaults) == 5)
        session.completeGoogleSignIn(googleSubjectId: "v44_a", email: "v44a@gmail.com", displayName: "V44 A", context: context)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: isolatedDefaults) == 15)

        // 2. QuickAudioReviewEngine chỉ lấy từ đã học (> New Word), ưu tiên Cần ôn thêm trước từ đến hạn và tuyệt đối loại trừ New Word
        let now = Date(timeIntervalSince1970: 1_768_100_000)
        let flaggedWord = VocabularyWord(
            word: "tenacious",
            partOfSpeech: "adjective",
            ipa: "/təˈneɪ.ʃəs/",
            vietnameseMeaning: "kiên trì",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            needsExtraReview: true,
            nextReviewAt: now.addingTimeInterval(3600)
        )
        let dueLearnedWord = VocabularyWord(
            word: "lucid",
            partOfSpeech: "adjective",
            ipa: "/ˈluː.sɪd/",
            vietnameseMeaning: "sáng suốt",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            nextReviewAt: now.addingTimeInterval(-600)
        )
        let unseenWord = VocabularyWord(
            word: "breeze",
            partOfSpeech: "noun",
            ipa: "/briːz/",
            vietnameseMeaning: "làn gió nhẹ",
            nextReviewAt: now.addingTimeInterval(86400)
        )
        context.insert(unseenWord)
        context.insert(dueLearnedWord)
        context.insert(flaggedWord)
        try context.save()

        let picked = QuickAudioReviewEngine.selectWords(in: context, limit: 10, now: now)
        #expect(picked.first?.id == flaggedWord.id)
        #expect(picked.contains(where: { $0.id == dueLearnedWord.id }))
        #expect(!picked.contains(where: { $0.id == unseenWord.id }))

        // 3. ScrollingoSharedWidgetStore round-trip
        let widgetStore = ScrollingoSharedWidgetStore(defaults: isolatedDefaults)
        let widgetPayload = ScrollingoSharedWidgetPayload(
            word: "perseverance",
            ipa: "/ˌpɜː·sɪˈvɪə·rəns/",
            vietnameseMeaning: "sự bền bỉ",
            exampleSentence: "Perseverance builds fluency.",
            streakDays: 4,
            todayGoalCompleted: 3,
            dailyWordGoal: 10,
            isStreakProtected: true,
            updatedAt: now
        )
        widgetStore.savePayload(widgetPayload, reloadTimelines: false)
        let loadedWidget = widgetStore.loadPayload()
        #expect(loadedWidget.word == "perseverance")
        #expect(loadedWidget.streakDays == 4)
        #expect(loadedWidget.dailyWordGoal == 10)
        #expect(loadedWidget.isStreakProtected == true)

        // 4. ScrollingoCloudSyncService: Firestore REST codec + merge không mất review/collection + Guest error trung thực + backup export/import
        let syncService = ScrollingoCloudSyncService(defaults: isolatedDefaults)
        session.signOut(context: context)
        let guestSync = await syncService.syncActiveAccount(context: context, accountManager: session)
        if case .success = guestSync {
            Issue.record("Guest cloud sync must honestly require Google/Apple sign-in")
        }

        let revLocal = ReviewRecordSnapshot(
            id: UUID(),
            wordID: flaggedWord.id,
            reviewedAt: now.addingTimeInterval(-120),
            resultTypeRaw: "correctFirstTry",
            hintLevelUsed: 0,
            timeTakenSeconds: 2.1,
            userResponse: "tenacious",
            stageRaw: "recallTyping",
            attemptNumber: 1,
            sessionTypeRaw: "newWords"
        )
        let revRemote = ReviewRecordSnapshot(
            id: UUID(),
            wordID: dueLearnedWord.id,
            reviewedAt: now,
            resultTypeRaw: "correctFirstTry",
            hintLevelUsed: 0,
            timeTakenSeconds: 1.8,
            userResponse: "lucid",
            stageRaw: "recallTyping",
            attemptNumber: 1,
            sessionTypeRaw: "review"
        )
        let colRemote = CustomCollectionSnapshot(
            id: UUID(),
            name: "IELTS Speaking Cloud",
            iconName: "cloud.fill",
            colorHex: "1D6BFF",
            summaryText: nil,
            cefrLevelTag: "B2",
            sortOrder: 0,
            isInMyLibrary: true,
            isEnabled: true,
            createdAt: now,
            wordIDs: [dueLearnedWord.id]
        )

        let localPayload = ScrollingoCloudSyncPayload(
            ownerId: "google_sync_user",
            displayName: "Sync User",
            updatedAt: now.addingTimeInterval(-60),
            workspace: AccountWorkspaceSnapshot(
                wordProgress: [
                    WordProgressRecordSnapshot(
                        wordID: flaggedWord.id,
                        memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
                        learningStatusRaw: "learning",
                        repetitionLevel: 1,
                        intervalDays: 1,
                        correctCount: 2,
                        incorrectCount: 0,
                        hintUsageCount: 0,
                        lastReviewedAt: now.addingTimeInterval(-60),
                        nextReviewAt: now.addingTimeInterval(86400)
                    )
                ],
                builtInCollections: [],
                customCollections: [],
                customWords: [],
                reviewRecords: [revLocal],
                activeSessionData: nil,
                preferences: .cleanDefaults
            )
        )
        let remotePayload = ScrollingoCloudSyncPayload(
            ownerId: "google_sync_user",
            displayName: "Sync User Updated",
            updatedAt: now,
            workspace: AccountWorkspaceSnapshot(
                wordProgress: [
                    WordProgressRecordSnapshot(
                        wordID: flaggedWord.id,
                        memoryLevelRaw: WordMemoryLevel.solid.rawValue,
                        learningStatusRaw: "reviewing",
                        repetitionLevel: 3,
                        intervalDays: 7,
                        correctCount: 5,
                        incorrectCount: 0,
                        hintUsageCount: 0,
                        lastReviewedAt: now,
                        nextReviewAt: now.addingTimeInterval(86400 * 7)
                    )
                ],
                builtInCollections: [],
                customCollections: [colRemote],
                customWords: [],
                reviewRecords: [revRemote],
                activeSessionData: nil,
                preferences: .cleanDefaults
            )
        )

        let encodedDoc = try ScrollingoCloudSyncService.encodeFirestoreDocument(payload: remotePayload)
        let decodedDoc = try ScrollingoCloudSyncService.decodeFirestoreDocument(data: encodedDoc)
        #expect(decodedDoc.ownerId == "google_sync_user")
        #expect(decodedDoc.workspace.customCollections.first?.name == "IELTS Speaking Cloud")

        let merged = ScrollingoCloudSyncService.mergePayloads(local: localPayload, remote: remotePayload)
        #expect(merged.workspace.reviewRecords.count == 2)
        #expect(merged.workspace.customCollections.contains(where: { $0.id == colRemote.id }))
        #expect(merged.workspace.wordProgress.first(where: { $0.wordID == flaggedWord.id })?.repetitionLevel == 3)

        let backupData = try syncService.exportWorkspaceBackupData(context: context, accountManager: session)
        let imported = try syncService.importWorkspaceBackupData(backupData, context: context, accountManager: session)
        #expect(imported.ownerId == session.currentAccount.id)
    }

    // MARK: - V48.0 Auto Cloud Backup & Collection Level Partitioning Tests

    @Test("V48.0 T1: ScrollingoCloudSyncService auto-backup eligibility, toggle default ON, guest/session guards & cooldown throttle")
    @MainActor
    func testV48_AutoCloudBackupEligibilityAndCooldown() {
        let suiteName = "com.vocabshield.tests.v48.autobackup.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let syncService = ScrollingoCloudSyncService(defaults: isolatedDefaults)
        #expect(syncService.isAutoBackupEnabled == true)

        let guestProfile = AccountProfile(
            id: "guest",
            provider: .guest,
            displayName: "Khách"
        )
        #expect(syncService.canRunAutoSync(for: guestProfile, force: true, hasRuntimeConfig: true) == false)

        let googleProfile = AccountProfile(
            id: "google_v48_user",
            provider: .google,
            displayName: "Minh Huy",
            email: "huy@example.com"
        )
        #expect(syncService.canRunAutoSync(for: googleProfile, force: false, hasRuntimeConfig: true) == false)

        syncService.saveFirebaseSession(
            ownerId: googleProfile.id,
            uid: "uid_v48",
            idToken: "token_v48",
            refreshToken: "refresh_v48"
        )
        #expect(syncService.canRunAutoSync(for: googleProfile, force: false, hasRuntimeConfig: false) == false)
        #expect(syncService.canRunAutoSync(for: googleProfile, force: false, hasRuntimeConfig: true) == true)

        syncService.isAutoBackupEnabled = false
        #expect(syncService.canRunAutoSync(for: googleProfile, force: true, hasRuntimeConfig: true) == false)
        syncService.isAutoBackupEnabled = true

        let t0 = Date(timeIntervalSince1970: 1_760_000_000)
        syncService.markAutoSyncAttempt(at: t0)
        #expect(syncService.canRunAutoSync(for: googleProfile, force: false, hasRuntimeConfig: true, now: t0.addingTimeInterval(15)) == false)
        #expect(syncService.canRunAutoSync(for: googleProfile, force: true, hasRuntimeConfig: true, now: t0.addingTimeInterval(15)) == true)
        #expect(syncService.canRunAutoSync(for: googleProfile, force: false, hasRuntimeConfig: true, now: t0.addingTimeInterval(ScrollingoCloudSyncService.defaultAutoSyncCooldownSeconds + 1)) == true)
    }

    @Test("V48.0 T2: CollectionLevelPartitioner classifies 200-word ForumFlash CSV cleanly across A1-C2 units (<=25 words each) without mutating stored cefrLevel")
    @MainActor
    func testV48_ForumFlash200WordCollectionLevelPartitioning() throws {
        let filename = "forumflash-cities-urban-life.csv"
        let csvContent = try #require(ForumFlashImporter.loadCSVContent(for: filename))
        let parsed = ForumFlashImporter.parseCSV(content: csvContent, filename: filename)
        #expect(parsed.rows.count == 200)

        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let words: [VocabularyWord] = parsed.rows.map { row in
            VocabularyWord(
                id: ForumFlashImporter.deterministicUUID(for: "word:\(row.sourceID)"),
                word: row.term,
                partOfSpeech: row.partOfSpeech,
                ipa: "",
                vietnameseMeaning: row.definition,
                cefrLevel: nil,
                sourceID: row.sourceID,
                sourceName: ForumFlashImporter.sourceName,
                sourceFile: filename,
                sourceRowID: row.rowNumber,
                createdAt: now
            )
        }

        let levels = CollectionLevelPartitioner.buildLevels(from: words)
        #expect(levels.count >= 5)
        #expect(levels.allSatisfy { !$0.words.isEmpty && $0.words.count <= CollectionLevelPartitioner.maxSingleCEFRBucketSize && $0.cefrLevel != nil })

        let cefrOrder = levels.compactMap { $0.cefrLevel?.rawValue }
        #expect(cefrOrder == cefrOrder.sorted())

        let allPartitionedIDs = levels.flatMap { $0.words.map(\.id) }
        #expect(allPartitionedIDs.count == 200)
        #expect(Set(allPartitionedIDs) == Set(words.map(\.id)))
        #expect(words.allSatisfy { $0.cefrLevel == nil && $0.parsedCEFRLevel == nil })
    }

    @Test("V48.0 T3: CollectionLevelPartitioner respects explicit A1-C2 tags and classifies untagged phrases into CEFR tiers without mutating cefrLevel")
    @MainActor
    func testV48_CEFRTaggedCollectionGroupingAndLargeBucketSplit() {
        let idiomWord = VocabularyWord(word: "hit the ground running", partOfSpeech: "Thành ngữ", ipa: "", vietnameseMeaning: "bắt nhịp nhanh", cefrLevel: nil)
        var words: [VocabularyWord] = [
            VocabularyWord(word: "apple", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "quả táo", cefrLevel: "A1"),
            VocabularyWord(word: "journey", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "chuyến đi", cefrLevel: "A2"),
            VocabularyWord(word: "paradigm", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "mô hình", cefrLevel: "C1"),
            idiomWord
        ]
        for idx in 1...28 {
            words.append(
                VocabularyWord(
                    word: "b1word_\(idx)",
                    partOfSpeech: "noun",
                    ipa: "",
                    vietnameseMeaning: "nghĩa \(idx)",
                    cefrLevel: "B1",
                    sourceRowID: idx
                )
            )
        }

        let levels = CollectionLevelPartitioner.buildLevels(from: words)
        #expect(levels.map(\.shortTitle) == ["A1", "A2", "B1 · P1", "B1 · P2", "C1", "C2"])
        #expect(levels[0].cefrLevel == .a1)
        #expect(levels[1].cefrLevel == .a2)
        #expect(levels[2].words.count == 20 && levels[2].cefrLevel == .b1)
        #expect(levels[3].words.count == 8 && levels[3].cefrLevel == .b1)
        #expect(levels[4].cefrLevel == .c1)
        #expect(levels[5].cefrLevel == .c2)
        #expect(idiomWord.cefrLevel == nil)
    }

    @Test("V48.0 T4: CollectionLevelPartitioner auto-selects first uncompleted CEFR level and scopes study/review sessions to chosen level")
    @MainActor
    func testV48_LevelProgressionAndScopedStudySelection() {
        var words: [VocabularyWord] = []
        for idx in 1...20 {
            words.append(
                VocabularyWord(
                    word: String(format: "w%02da", idx),
                    partOfSpeech: "Danh từ",
                    ipa: "",
                    vietnameseMeaning: "từ A2 số \(idx)",
                    cefrLevel: nil,
                    sourceRowID: idx
                )
            )
        }
        for idx in 1...20 {
            words.append(
                VocabularyWord(
                    word: String(format: "academicterm%02d", idx),
                    partOfSpeech: "Danh từ",
                    ipa: "",
                    vietnameseMeaning: "từ C1 số \(idx)",
                    cefrLevel: nil,
                    sourceRowID: 20 + idx
                )
            )
        }

        let initialLevels = CollectionLevelPartitioner.buildLevels(from: words)
        #expect(initialLevels.map(\.id) == ["cefr:A2", "cefr:C1"])
        #expect(CollectionLevelPartitioner.defaultSelectedLevelID(in: initialLevels) == "cefr:A2")

        let level2Pick = CollectionLevelPartitioner.selectWordsForStudySession(in: initialLevels[1], limit: 5)
        let level2IDs = Set(initialLevels[1].words.map(\.id))
        #expect(level2Pick.mode == .newWords)
        #expect(level2Pick.words.count == 5)
        #expect(level2Pick.words.allSatisfy { level2IDs.contains($0.id) })

        for w in initialLevels[0].words {
            w.learningStatusRaw = "reviewing"
            w.repetitionLevel = 1
            w.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
            w.learnedAt = Date()
        }

        let progressedLevels = CollectionLevelPartitioner.buildLevels(from: words)
        #expect(progressedLevels[0].isCompleted == true)
        #expect(CollectionLevelPartitioner.defaultSelectedLevelID(in: progressedLevels) == "cefr:C1")

        let completedLevelReview = CollectionLevelPartitioner.selectWordsForStudySession(in: progressedLevels[0], limit: 5)
        let level1IDs = Set(progressedLevels[0].words.map(\.id))
        #expect(completedLevelReview.mode == .review)
        #expect(completedLevelReview.words.count == 5)
        #expect(completedLevelReview.words.allSatisfy { level1IDs.contains($0.id) })
    }

    @Test("V48.0 T5: QuizEngine preferredCEFRLevel focuses chosen CEFR tier and VocabularyStatisticsService populates cefrProgressByLevel")
    @MainActor
    func testV48_PreferredCEFRFocusAndSnapshotProgressMap() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let suiteName = "com.vocabshield.tests.v48.cefrstats.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let topic = VocabularyTopic(
            name: "CEFR Focus Suite",
            iconName: "book.fill",
            colorHex: "2563EB",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true
        )
        context.insert(topic)

        let a1Word = VocabularyWord(word: "hello", partOfSpeech: "interjection", ipa: "", vietnameseMeaning: "xin chào", cefrLevel: "A1", topics: [topic])
        let b1New = VocabularyWord(word: "criteria", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "tiêu chí", cefrLevel: "B1", topics: [topic])
        let b1Learned = VocabularyWord(
            word: "strategy",
            partOfSpeech: "noun",
            ipa: "",
            vietnameseMeaning: "chiến lược",
            learningStatusRaw: "reviewing",
            repetitionLevel: 1,
            learnedAt: Date(),
            cefrLevel: "B1",
            topics: [topic]
        )
        b1Learned.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
        let b2Word = VocabularyWord(word: "resilient", partOfSpeech: "adjective", ipa: "", vietnameseMeaning: "kiên cường", cefrLevel: "B2", topics: [topic])

        context.insert(a1Word)
        context.insert(b1New)
        context.insert(b1Learned)
        context.insert(b2Word)
        try context.save()

        let autoPick = QuizEngine.fetchWordsForNewLearningSession(context: context, preferredCEFRLevel: nil, count: 1)
        #expect(autoPick.words.first?.id == a1Word.id)

        let b1Pick = QuizEngine.fetchWordsForNewLearningSession(context: context, preferredCEFRLevel: .b1, count: 2)
        #expect(b1Pick.words.count == 1)
        #expect(b1Pick.words.first?.id == b1New.id)

        let snapshot = VocabularyStatisticsService.computeSnapshot(context: context, defaults: isolatedDefaults)
        #expect(snapshot.cefrProgressByLevel[.a1]?.totalCount == 1)
        #expect(snapshot.cefrProgressByLevel[.a1]?.learnedCount == 0)
        #expect(snapshot.cefrProgressByLevel[.b1]?.totalCount == 2)
        #expect(snapshot.cefrProgressByLevel[.b1]?.learnedCount == 1)
        #expect(snapshot.cefrProgressByLevel[.b1]?.eligibleNewCount == 1)
        #expect(snapshot.cefrProgressByLevel[.b2]?.totalCount == 1)
        #expect(snapshot.cefrProgressByLevel[.c2]?.totalCount == 0)
    }

    @Test("V49.0 T1: CEFRLevelClassifier classifies all 5000 ForumFlash words across A1-C2, caches O(1) counts per topic & supports focused C1 sessions without mutating raw cefrLevel")
    @MainActor
    func testV49_Full5000ForumFlashCEFRClassificationCachingSnapshotAndStudyFocus() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let suiteName = "com.vocabshield.tests.v49.cefr.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let report = ForumFlashImporter.importAllBundledCSVFiles(context: context)
        #expect(report.insertedWordsCount == 5_000)

        let ffTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
            .filter { $0.isForumFlashCollection }
            .sorted { $0.name < $1.name }
        #expect(ffTopics.count == 25)
        #expect(ffTopics.allSatisfy { !($0.cachedCEFRCountsRaw ?? "").isEmpty })

        let allFFWords = try context.fetch(FetchDescriptor<VocabularyWord>())
            .filter { $0.sourceName == ForumFlashImporter.sourceName }
        #expect(allFFWords.count == 5_000)
        #expect(allFFWords.allSatisfy { $0.cefrLevel == nil })

        var overallCounts: [CEFRLevel: Int] = [:]
        for w in allFFWords {
            overallCounts[CEFRLevelClassifier.effectiveCEFRLevel(for: w), default: 0] += 1
        }
        for level in CEFRLevel.allCases {
            #expect((overallCounts[level] ?? 0) > 0, "Expected non-zero ForumFlash words in CEFR \(level.code)")
        }

        for topic in ffTopics.prefix(5) {
            CollectionManagementService.addBuiltInCollectionToLibrary(topic, context: context)
            let units = CollectionLevelPartitioner.buildLevels(from: topic.words)
            #expect(units.allSatisfy { $0.words.count <= CollectionLevelPartitioner.maxSingleCEFRBucketSize })
        }
        try context.save()

        let snapshot = VocabularyStatisticsService.computeSnapshot(context: context, defaults: isolatedDefaults)
        let cefrLibrarySum = CEFRLevel.allCases.reduce(0) { $0 + (snapshot.cefrProgressByLevel[$1]?.totalCount ?? 0) }
        #expect(cefrLibrarySum == snapshot.libraryWordsCount)
        #expect((snapshot.cefrProgressByLevel[.b1]?.totalCount ?? 0) > 100)
        #expect((snapshot.cefrProgressByLevel[.b2]?.totalCount ?? 0) > 100)
        #expect((snapshot.cefrProgressByLevel[.c1]?.totalCount ?? 0) > 50)
        #expect((snapshot.cefrProgressByLevel[.c2]?.totalCount ?? 0) > 20)

        let c1Pick = QuizEngine.fetchWordsForNewLearningSession(context: context, preferredCEFRLevel: .c1, count: 4)
        #expect(c1Pick.words.count == 4)
        #expect(c1Pick.words.allSatisfy { CEFRLevelClassifier.effectiveCEFRLevel(for: $0) == .c1 })
    }

    // MARK: - V50.0 Daily New Words Limit & Home Width-Bounded Scroll Tests

    @Test("V50.0 T1: Daily new words limit defaults, quota enforcement, unlimited mode & per-account isolation")
    @MainActor
    func testV50_DailyNewWordsLimitConfigurationQuotaAndAccountIsolation() throws {
        let suiteName = "com.vocabshield.tests.v50.dailylimit.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        #expect(DailyGoalAndStreakService.currentDailyNewWordsLimit(defaults: isolatedDefaults) == 20)
        #expect(DailyGoalAndStreakService.supportedDailyNewWordsLimits == [5, 10, 15, 20, 30, 0])

        #expect(DailyGoalAndStreakService.effectiveNewWordsCountForSession(requestedPerSession: 5, learnedNewToday: 8, dailyLimit: 10) == 2)
        #expect(DailyGoalAndStreakService.effectiveNewWordsCountForSession(requestedPerSession: 5, learnedNewToday: 10, dailyLimit: 10) == 0)
        #expect(DailyGoalAndStreakService.remainingNewWordsQuotaToday(learnedNewToday: 8, limit: 10) == 2)

        DailyGoalAndStreakService.setDailyNewWordsLimit(0, defaults: isolatedDefaults)
        #expect(DailyGoalAndStreakService.currentDailyNewWordsLimit(defaults: isolatedDefaults) == 0)
        #expect(DailyGoalAndStreakService.remainingNewWordsQuotaToday(learnedNewToday: 50, limit: 0) == nil)
        #expect(DailyGoalAndStreakService.effectiveNewWordsCountForSession(requestedPerSession: 5, learnedNewToday: 50, dailyLimit: 0) == 5)

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let session = AccountSessionManager(defaults: isolatedDefaults)
        session.completeGoogleSignIn(googleSubjectId: "v50_a", email: "v50a@gmail.com", displayName: "V50 A", context: context)
        DailyGoalAndStreakService.setDailyNewWordsLimit(15, defaults: isolatedDefaults)
        session.completeGoogleSignIn(googleSubjectId: "v50_b", email: "v50b@gmail.com", displayName: "V50 B", context: context)
        #expect(DailyGoalAndStreakService.currentDailyNewWordsLimit(defaults: isolatedDefaults) == 20)
        session.completeGoogleSignIn(googleSubjectId: "v50_a", email: "v50a@gmail.com", displayName: "V50 A", context: context)
        #expect(DailyGoalAndStreakService.currentDailyNewWordsLimit(defaults: isolatedDefaults) == 15)
    }

    @Test("V50.0 T2: VocabularyStatisticsService tracks todayNewWordsLearnedCount and remaining daily new-word quota accurately")
    @MainActor
    func testV50_StatisticsSnapshotDailyNewWordsQuota() throws {
        let suiteName = "com.vocabshield.tests.v50.statsquota.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let topic = VocabularyTopic(
            name: "Daily Quota Suite",
            iconName: "calendar",
            colorHex: "1D6BFF",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true
        )
        context.insert(topic)

        let now = Date(timeIntervalSince1970: 1_770_000_000)
        for idx in 1...5 {
            let w = VocabularyWord(
                word: "quotaword\(idx)",
                partOfSpeech: "noun",
                ipa: "",
                vietnameseMeaning: "từ \(idx)",
                learningStatusRaw: "reviewing",
                repetitionLevel: 1,
                learnedAt: now,
                cefrLevel: "A1",
                topics: [topic]
            )
            w.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
            context.insert(w)
        }
        try context.save()

        DailyGoalAndStreakService.setDailyNewWordsLimit(5, defaults: isolatedDefaults)
        let cappedSnapshot = VocabularyStatisticsService.computeSnapshot(context: context, now: now, defaults: isolatedDefaults)
        #expect(cappedSnapshot.todayNewWordsLearnedCount == 5)
        #expect(cappedSnapshot.dailyNewWordsLimit == 5)
        #expect(cappedSnapshot.remainingNewWordsToday == 0)
        #expect(cappedSnapshot.isDailyNewWordsLimitReached == true)

        DailyGoalAndStreakService.setDailyNewWordsLimit(15, defaults: isolatedDefaults)
        let openSnapshot = VocabularyStatisticsService.computeSnapshot(context: context, now: now, defaults: isolatedDefaults)
        #expect(openSnapshot.todayNewWordsLearnedCount == 5)
        #expect(openSnapshot.dailyNewWordsLimit == 15)
        #expect(openSnapshot.remainingNewWordsToday == 10)
        #expect(openSnapshot.isDailyNewWordsLimitReached == false)
    }

    #if canImport(UIKit)
    @Test("V50.0 T3: HomeView ScrollView content width strictly fits 375pt and 393pt viewports with zero horizontal drift overflow")
    @MainActor
    func testV50_HomeViewScrollViewHasNoHorizontalOverflowOnCompactAndStandardWidths() async throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let topic = VocabularyTopic(
            name: "Compact Width Stress Collection With Longer Title",
            iconName: "book.fill",
            colorHex: "1D6BFF",
            isDefault: false,
            isEnabled: true,
            isInMyLibrary: true
        )
        context.insert(topic)

        for idx in 1...12 {
            let dueWord = VocabularyWord(
                word: "driftcheck\(idx)",
                partOfSpeech: "noun",
                ipa: "",
                vietnameseMeaning: "kiểm tra cuộn ngang \(idx)",
                learningStatusRaw: "reviewing",
                repetitionLevel: 2,
                learnedAt: Date().addingTimeInterval(-86400),
                cefrLevel: "A2",
                nextReviewAt: Date().addingTimeInterval(-3600),
                topics: [topic]
            )
            dueWord.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
            context.insert(dueWord)
        }
        try context.save()

        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true)

        func allScrollViews(in root: UIView) -> [UIScrollView] {
            var found: [UIScrollView] = []
            if let sv = root as? UIScrollView {
                found.append(sv)
            }
            for sub in root.subviews {
                found.append(contentsOf: allScrollViews(in: sub))
            }
            return found
        }

        for width in [CGFloat(375), CGFloat(393)] {
            let root = HomeView()
                .modelContainer(db.modelContainer)
            let host = UIHostingController(rootView: root)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 812))
            window.rootViewController = host
            window.makeKeyAndVisible()
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            try? await Task.sleep(nanoseconds: 120_000_000)
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()

            let scrollViews = allScrollViews(in: host.view)
            #expect(!scrollViews.isEmpty)
            for sv in scrollViews {
                #expect(sv.contentSize.width <= sv.bounds.width + 1.0)
            }

            window.isHidden = true
            window.rootViewController = nil
        }
    }
    #endif
}
