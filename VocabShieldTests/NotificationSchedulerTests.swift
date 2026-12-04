import Foundation
import Testing
@testable import VocabShield

@Suite("Passive Notification Scheduler & Payload Tests")
struct NotificationSchedulerTests {

    @Test("formatPayload matches Word, IPA and Vietnamese Meaning")
    func testFormatPayloadFull() {
        let word = VocabularyWord(
            word: "serendipity",
            partOfSpeech: "noun",
            ipa: "/ˌser.ənˈdɪp.ə.ti/",
            vietnameseMeaning: "sự may mắn tình cờ",
            exampleSentence: "Finding this book was sheer serendipity."
        )

        let (title, subtitle, body) = NotificationScheduler.formatPayload(word: word)

        #expect(title.contains("Scrollingo"))
        #expect(!title.contains("VocabShield"))
        #expect(!title.contains("Mầm"))
        #expect(subtitle.contains("serendipity"))
        #expect(subtitle.contains("/ˌser.ənˈdɪp.ə.ti/"))
        #expect(body.contains("sự may mắn tình cờ"))
        #expect(body.contains("Finding this book was sheer serendipity."))
    }

    @Test("formatPayload formats cleanly when IPA and sentence are empty")
    func testFormatPayloadMinimal() {
        let word = VocabularyWord(
            word: "focus",
            partOfSpeech: "verb",
            ipa: "",
            vietnameseMeaning: "tập trung"
        )

        let (_, subtitle, body) = NotificationScheduler.formatPayload(word: word)

        #expect(subtitle == "focus")
        #expect(body == "tập trung")
        #expect(!body.contains("VD:"))
    }

    @Test("Default NotificationPreference seeds exact hours 07:30, 12:15, and 22:30")
    func testPreferenceDefaultHours() {
        let pref = NotificationPreference()

        #expect(pref.isEnabled == true)
        #expect(pref.morningEnabled == true)
        #expect(pref.morningTimeHour == 7)
        #expect(pref.morningTimeMinute == 30)

        #expect(pref.middayEnabled == true)
        #expect(pref.middayTimeHour == 12)
        #expect(pref.middayTimeMinute == 15)

        #expect(pref.nightEnabled == true)
        #expect(pref.nightTimeHour == 22)
        #expect(pref.nightTimeMinute == 30)
    }

    @Test("Disabled preference returns 0 scheduled notifications")
    func testDisabledPreferenceCancels() async {
        let scheduler = NotificationScheduler.shared
        let pref = NotificationPreference(isEnabled: false)
        let word = VocabularyWord(word: "test", partOfSpeech: "noun", ipa: "", vietnameseMeaning: "thử")

        let count = await scheduler.scheduleDailyNotifications(preference: pref, words: [word])
        #expect(count == 0)
    }

    @Test("Study reminder content has no extra image attachment and keeps payload metadata")
    func testBuildStudyReminderContentHasNoAttachment() {
        let word = VocabularyWord(
            word: "resilient",
            partOfSpeech: "adj",
            ipa: "/rɪˈzɪl.jənt/",
            vietnameseMeaning: "kiên cường",
            exampleSentence: "She remained resilient."
        )

        let soundOnContent = NotificationScheduler.buildStudyReminderContent(word: word, soundEnabled: true)
        #expect(soundOnContent.attachments.isEmpty)
        #expect(soundOnContent.categoryIdentifier == NotificationScheduler.studyCategoryIdentifier)
        #expect(soundOnContent.title == "Scrollingo • Nhắc từ mới")
        #expect(soundOnContent.subtitle == "resilient  /rɪˈzɪl.jənt/")
        #expect(soundOnContent.body == "kiên cường\nVD: She remained resilient.")
        #expect((soundOnContent.userInfo["wordId"] as? String) == word.id.uuidString)
        #expect((soundOnContent.userInfo["word"] as? String) == "resilient")
        #expect(soundOnContent.sound != nil)

        let soundOffContent = NotificationScheduler.buildStudyReminderContent(word: word, soundEnabled: false)
        #expect(soundOffContent.attachments.isEmpty)
        #expect(soundOffContent.sound == nil)
    }

    @Test("Legacy VocabShield reminder identifiers are tracked separately for cleanup")
    func testLegacyIdentifiersDoNotOverlapCurrentIdentifiers() {
        #expect(NotificationScheduler.legacyStudyReminderIdentifiers == [
            "vocabshield.notification.morning",
            "vocabshield.notification.midday",
            "vocabshield.notification.night"
        ])
        let currentSet = Set(NotificationScheduler.studyReminderIdentifiers)
        let legacySet = Set(NotificationScheduler.legacyStudyReminderIdentifiers)
        #expect(currentSet.isDisjoint(with: legacySet))
    }

    @Test("resolvedStudyReminderSlots preserves custom reminder hours and toggles")
    func testResolvedStudyReminderSlotsPreservesUserPreferences() {
        let pref = NotificationPreference(
            isEnabled: true,
            morningEnabled: true,
            morningTimeHour: 8,
            morningTimeMinute: 45,
            middayEnabled: false,
            middayTimeHour: 13,
            middayTimeMinute: 0,
            nightEnabled: true,
            nightTimeHour: 21,
            nightTimeMinute: 15
        )

        let slots = NotificationScheduler.resolvedStudyReminderSlots(for: pref)
        #expect(slots.count == 2)
        #expect(slots[0].identifier == "scrollingo.notification.morning")
        #expect(slots[0].hour == 8 && slots[0].minute == 45)
        #expect(slots[1].identifier == "scrollingo.notification.night")
        #expect(slots[1].hour == 21 && slots[1].minute == 15)
    }
}
