import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("SwiftData DatabaseService & Seeding Tests")
struct DatabaseServiceTests {

    @Test("InMemory DatabaseService initializes cleanly and seeds 10 default topics")
    @MainActor
    func testSeedDefaultTopics() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let descriptor = FetchDescriptor<VocabularyTopic>()
        let topics = try context.fetch(descriptor)

        #expect(topics.count == 10)
        let topicNames = Set(topics.map { $0.name })
        #expect(topicNames.contains("Daily Life"))
        #expect(topicNames.contains("Work"))
        #expect(topicNames.contains("Technology"))
        #expect(topicNames.contains("Education"))
        #expect(topicNames.contains("Health"))
        #expect(topicNames.contains("Travel"))
        #expect(topicNames.contains("Communication"))
        #expect(topicNames.contains("Business"))
        #expect(topicNames.contains("Architecture"))
        #expect(topicNames.contains("IELTS / TOEIC"))
    }

    @Test("InMemory DatabaseService seeds default notification preferences with 3 milestones")
    @MainActor
    func testSeedNotificationPreferences() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        let descriptor = FetchDescriptor<NotificationPreference>()
        let prefs = try context.fetch(descriptor)

        #expect(prefs.count == 1)
        let pref = try #require(prefs.first)
        #expect(pref.isEnabled == true)
        #expect(pref.morningTimeHour == 7)
        #expect(pref.morningTimeMinute == 30)
        #expect(pref.middayTimeHour == 12)
        #expect(pref.middayTimeMinute == 15)
        #expect(pref.nightTimeHour == 22)
        #expect(pref.nightTimeMinute == 30)
    }

    @Test("Inserting a vocabulary word and linking it to a topic succeeds")
    @MainActor
    func testVocabularyWordRelationship() throws {
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext

        var topicDescriptor = FetchDescriptor<VocabularyTopic>()
        topicDescriptor.fetchLimit = 1
        let topic = try #require(try context.fetch(topicDescriptor).first)

        let word = VocabularyWord(
            word: "Serendipity",
            partOfSpeech: "noun",
            ipa: "/ˌser.ənˈdɪp.ə.ti/",
            vietnameseMeaning: "Sự tình cờ may mắn",
            exampleSentence: "Finding this book was pure serendipity.",
            topics: [topic]
        )
        context.insert(word)
        try context.save()

        let wordDescriptor = FetchDescriptor<VocabularyWord>()
        let words = try context.fetch(wordDescriptor)
        #expect(words.count == 1)
        #expect(words.first?.word == "Serendipity")
        #expect(words.first?.topics.first?.name == topic.name)
    }
}
