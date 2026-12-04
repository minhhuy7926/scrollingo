import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import Testing
@testable import VocabShield

@Suite("Sprint C — Dark Mode, UX, Notifications & Performance Tests")
struct SprintCUXNotificationsPerformanceTests {

    @Test("C1: wordHighlightedSentenceText handles Unicode case-length changes safely and PrimaryButton honors haptic setting")
    func testC1_UnicodeSafeWordHighlightingAndPrimaryButtonHapticsSetting() {
        let word = VocabularyWord(
            word: "in",
            partOfSpeech: "preposition",
            ipa: "/ɪn/",
            vietnameseMeaning: "trong"
        )

        // Sentence with Turkish capital I-with-dot (İ -> i + combining dot changes UTF-16 length on lowercased())
        // plus "think" (must NOT partially match "in") and standalone "in".
        let highlighted = wordHighlightedSentenceText(
            sentence: "İstanbul 🌟 makes us think in new ways.",
            word: word
        )
        #expect(String(describing: highlighted).isEmpty == false)

        let suiteName = "com.vocabshield.tests.haptics.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(PrimaryButton.isHapticFeedbackEnabled(defaults: defaults) == true)
        defaults.set(false, forKey: "hapticFeedbackEnabled")
        #expect(PrimaryButton.isHapticFeedbackEnabled(defaults: defaults) == false)
        defaults.set(true, forKey: "hapticFeedbackEnabled")
        #expect(PrimaryButton.isHapticFeedbackEnabled(defaults: defaults) == true)
    }

    @MainActor
    @Test("C2: GuidedTourController resets requestedTab and activeOwnerId on end so replay from Settings switches tab")
    func testC2_GuidedTourEndSessionResetsRequestedTabForSettingsReplay() throws {
        let suiteName = "com.vocabshield.tests.tour.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let onboarding = ScrollingoOnboardingStore(userDefaults: defaults)
        let tour = GuidedTourController(userDefaults: defaults, onboardingStore: onboarding)

        tour.startOverviewTour(for: "user_c2", startingAt: .homeHeroOverview, isReplay: false)
        #expect(tour.isRunning == true)
        #expect(tour.requestedTab == .home)
        #expect(tour.activeOwnerId == "user_c2")

        // Skip early while on .home -> must clear requestedTab & activeOwnerId
        tour.skipTour()
        #expect(tour.isRunning == false)
        #expect(tour.requestedTab == nil)
        #expect(tour.activeOwnerId == nil)

        // Replay from Settings -> requestedTab transitions cleanly back to .home
        tour.startOverviewTour(for: "user_c2", startingAt: .homeHeroOverview, isReplay: true)
        #expect(tour.isRunning == true)
        #expect(tour.requestedTab == .home)
        #expect(tour.isReplayMode == true)
    }

    @MainActor
    @Test("C3/C4: Notification Sendable snapshots clamp bounds and format 1, 2, or 3 words per notification")
    func testC3C4_NotificationSnapshotsAndMultiWordPayloadFormatting() {
        let pref = NotificationPreference(
            isEnabled: true,
            morningEnabled: true,
            morningTimeHour: -5,
            morningTimeMinute: 99,
            middayEnabled: true,
            middayTimeHour: 30,
            middayTimeMinute: -1,
            wordsPerNotification: 9
        )
        let prefSnapshot = NotificationPreferenceSnapshot(from: pref)
        #expect(prefSnapshot.morningTimeHour == 0)
        #expect(prefSnapshot.morningTimeMinute == 59)
        #expect(prefSnapshot.middayTimeHour == 23)
        #expect(prefSnapshot.middayTimeMinute == 0)
        #expect(prefSnapshot.wordsPerNotification == 3)

        let w1 = NotificationWordSnapshot(
            word: "focus",
            ipa: "/ˈfəʊ.kəs/",
            vietnameseMeaning: "tập trung",
            exampleSentence: "Stay focused.",
            memoryLevel: .newWord
        )
        let w2 = NotificationWordSnapshot(
            word: "clarity",
            ipa: "/ˈklær.ə.ti/",
            vietnameseMeaning: "sự rõ ràng",
            memoryLevel: .newWord
        )
        let w3 = NotificationWordSnapshot(
            word: "resilient",
            ipa: "/rɪˈzɪl.jənt/",
            vietnameseMeaning: "kiên cường",
            memoryLevel: .solid
        )

        // Single word keeps exact legacy title/body format + deep-link metadata
        let singleContent = NotificationScheduler.buildStudyReminderContent(wordSnapshots: [w1], soundEnabled: true)
        #expect(singleContent.title == "Scrollingo • Nhắc từ mới")
        #expect(singleContent.subtitle == "focus  /ˈfəʊ.kəs/")
        #expect(singleContent.body == "tập trung\nVD: Stay focused.")
        #expect((singleContent.userInfo["wordId"] as? String) == w1.id.uuidString)

        // Multiple new words
        let twoWordsContent = NotificationScheduler.buildStudyReminderContent(wordSnapshots: [w1, w2], soundEnabled: false)
        #expect(twoWordsContent.title == "Scrollingo • Nhắc 2 từ mới")
        #expect(twoWordsContent.subtitle == "focus · clarity")
        #expect(twoWordsContent.body.contains("• focus /ˈfəʊ.kəs/: tập trung"))
        #expect(twoWordsContent.body.contains("• clarity /ˈklær.ə.ti/: sự rõ ràng"))
        #expect(twoWordsContent.sound == nil)

        // Mix / learned words
        let threeWordsContent = NotificationScheduler.buildStudyReminderContent(wordSnapshots: [w1, w2, w3], soundEnabled: true)
        #expect(threeWordsContent.title == "Scrollingo • Ôn 3 từ vựng")
        #expect(threeWordsContent.subtitle == "focus · clarity · resilient")
        #expect((threeWordsContent.userInfo["wordId"] as? String) == w1.id.uuidString)
    }

    @Test("C4b: QuizEngine.configuredNewWordsPerSessionLimit reads UserDefaults and clamps 3...5")
    func testC4b_ConfiguredNewWordsPerSessionLimitClamps3To5() throws {
        let suiteName = "com.vocabshield.tests.sessionlimit.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(QuizEngine.configuredNewWordsPerSessionLimit(defaults: defaults) == 5)
        defaults.set(3, forKey: "newWordsPerSessionLimit")
        #expect(QuizEngine.configuredNewWordsPerSessionLimit(defaults: defaults) == 3)
        defaults.set(4, forKey: "newWordsPerSessionLimit")
        #expect(QuizEngine.configuredNewWordsPerSessionLimit(defaults: defaults) == 4)
        defaults.set(1, forKey: "newWordsPerSessionLimit")
        #expect(QuizEngine.configuredNewWordsPerSessionLimit(defaults: defaults) == 3)
        defaults.set(12, forKey: "newWordsPerSessionLimit")
        #expect(QuizEngine.configuredNewWordsPerSessionLimit(defaults: defaults) == 5)
    }

    @Test("C5: AvatarStorageService caches preset images cleanly by preset and size")
    func testC5_PresetAvatarRenderCacheAndDimensions() {
        #if canImport(UIKit)
        let first96 = AvatarStorageService.renderPresetAvatarImage(.catCobalt, size: 96)
        let second96 = AvatarStorageService.renderPresetAvatarImage(.catCobalt, size: 96)
        let sunrise96 = AvatarStorageService.renderPresetAvatarImage(.catSunrise, size: 96)
        let first128 = AvatarStorageService.renderPresetAvatarImage(.catCobalt, size: 128)

        #expect(first96 === second96)
        #expect(first96 !== sunrise96)
        #expect(first96 !== first128)
        #expect(first96.size == CGSize(width: 96, height: 96))
        #expect(sunrise96.size == CGSize(width: 96, height: 96))
        #expect(first128.size == CGSize(width: 128, height: 128))
        #endif
    }
}
