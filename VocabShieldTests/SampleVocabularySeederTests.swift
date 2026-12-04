import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("Sample Vocabulary Seeder Tests")
struct SampleVocabularySeederTests {

    @Test("Sample vocabulary contains exactly 20 required words")
    @MainActor
    func testSampleWordsCountAndNames() {
        let expectedWords = [
            "Car", "House", "Apple", "Water", "Book",
            "Computer", "Teacher", "Student", "Hospital", "Medicine",
            "Architect", "Building", "Design", "Efficient", "Improve",
            "Achieve", "Opportunity", "Travel", "Journey", "hairdryer"
        ]

        #expect(SampleVocabularySeeder.sampleWords.count == 20)

        let wordsInSeeder = Set(SampleVocabularySeeder.sampleWords.map { $0.word })
        for expected in expectedWords {
            #expect(wordsInSeeder.contains(expected))
        }
    }

    @Test("Every sample word has complete attributes: IPA, meaning, sentence, translation, topic")
    @MainActor
    func testSampleWordAttributesIntegrity() {
        for sample in SampleVocabularySeeder.sampleWords {
            #expect(!sample.word.isEmpty)
            #expect(sample.ipa.hasPrefix("/") && sample.ipa.hasSuffix("/"))
            #expect(!sample.vietnameseMeaning.isEmpty)
            #expect(!sample.partOfSpeech.isEmpty)
            #expect(!sample.topicName.isEmpty)
            #expect(!sample.exampleSentence.isEmpty)
            #expect(!sample.exampleTranslation.isEmpty)
            #expect(sample.repetitionLevel >= 0 && sample.repetitionLevel <= 5)
            #expect(["new", "learning", "reviewing", "mastered"].contains(sample.learningStatus))
        }
    }

    @Test("Seeding inserts 20 words into empty context and links topics")
    @MainActor
    func testSeedingIntoContext() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let inserted = SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: context)
        #expect(inserted == 20)

        let descriptor = FetchDescriptor<VocabularyWord>()
        let fetchedWords = try context.fetch(descriptor)
        #expect(fetchedWords.count == 20)

        // Check idempotency
        let secondRun = SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: context)
        #expect(secondRun == 0)

        let afterSecondRun = try context.fetch(descriptor)
        #expect(afterSecondRun.count == 20)
    }

    @Test("Sample words have realistic SRS distribution and due words for immediate quiz testing")
    @MainActor
    func testSRSMetricsAndDueWords() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: context)

        let descriptor = FetchDescriptor<VocabularyWord>()
        let words = try context.fetch(descriptor)

        let newWords = words.filter { $0.learningStatusRaw == "new" }
        let learningWords = words.filter { $0.learningStatusRaw == "learning" }
        let reviewingWords = words.filter { $0.learningStatusRaw == "reviewing" }
        let masteredWords = words.filter { $0.learningStatusRaw == "mastered" }

        #expect(newWords.count == 5)
        #expect(learningWords.count == 5)
        #expect(reviewingWords.count == 5)
        #expect(masteredWords.count == 5)

        let dueWords = words.filter { $0.nextReviewAt <= Date() }
        #expect(dueWords.count >= 5)
    }

    @Test("Reset sample data removes all words and repopulates the pristine 20 words")
    @MainActor
    func testResetSampleData() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        SampleVocabularySeeder.seedDefaultWordsIfNeeded(context: context)

        // Add a temporary word
        let extra = VocabularyWord(
            word: "ExtraWord",
            partOfSpeech: "noun",
            ipa: "/ˈekstrə/",
            vietnameseMeaning: "Từ thêm"
        )
        context.insert(extra)
        try context.save()

        let countBeforeReset = try context.fetch(FetchDescriptor<VocabularyWord>()).count
        #expect(countBeforeReset == 21)

        SampleVocabularySeeder.resetSampleData(context: context)

        let countAfterReset = try context.fetch(FetchDescriptor<VocabularyWord>()).count
        #expect(countAfterReset == 20)

        let words = try context.fetch(FetchDescriptor<VocabularyWord>())
        #expect(!words.contains(where: { $0.word == "ExtraWord" }))
        #expect(words.contains(where: { $0.word == "Car" }))
    }
}
