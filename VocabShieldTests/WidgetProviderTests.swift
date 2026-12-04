import Foundation
import Testing
@testable import VocabShield

@Suite("Widget Provider & Timeline Tests")
struct WidgetProviderTests {

    @Test("WordOfTheDayEntry initializes with default values")
    func testWordOfTheDayEntryDefaults() {
        let entry = WordOfTheDayEntry()
        #expect(!entry.word.isEmpty)
        #expect(!entry.ipa.isEmpty)
        #expect(!entry.vietnameseMeaning.isEmpty)
        #expect(entry.streakDays >= 0)
    }

    @Test("WordOfTheDayEntry custom values are preserved accurately")
    func testWordOfTheDayCustomValues() {
        let customDate = Date()
        let entry = WordOfTheDayEntry(
            date: customDate,
            word: "perseverance",
            ipa: "ˌpɜː.sɪˈvɪə.rəns",
            vietnameseMeaning: "sự kiên trì",
            exampleSentence: "Perseverance leads to success.",
            streakDays: 7
        )

        #expect(entry.word == "perseverance")
        #expect(entry.ipa == "ˌpɜː.sɪˈvɪə.rəns")
        #expect(entry.vietnameseMeaning == "sự kiên trì")
        #expect(entry.exampleSentence == "Perseverance leads to success.")
        #expect(entry.streakDays == 7)
    }

    @Test("Deep link URL formatting for word of the day")
    func testDeepLinkURLFormat() {
        let word = "resilience"
        let url = URL(string: "scrollingo://word/\(word)")
        #expect(url != nil)
        #expect(url?.scheme == "scrollingo")
        #expect(url?.host == "word")
        #expect(url?.path == "/\(word)")
    }

    @Test("ScrollingoSharedWidgetStore V46.0 deck snapshot, advance, flip, preferences & timeline rotation")
    func testWidgetDeckStoreAndTimelineRotation() {
        let suiteName = "test.scrollingo.widget.v46.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ScrollingoSharedWidgetStore(defaults: defaults)
        let prefs = ScrollingoWidgetPreferences(
            displayMode: .flashcard,
            wordSource: .dueOnly,
            refreshInterval: .every30Minutes
        )
        store.savePreferences(prefs, reloadTimelines: false)

        let w1 = ScrollingoWidgetWordItem(
            id: UUID(),
            word: "resilient",
            ipa: "/rɪˈzɪl·i·ənt/",
            partOfSpeech: "adjective",
            vietnameseMeaning: "kiên cường",
            exampleSentence: "Stay resilient.",
            memoryLevelLabel: "Làm quen",
            cefrLevel: "B2"
        )
        let w2 = ScrollingoWidgetWordItem(
            id: UUID(),
            word: "lucid",
            ipa: "/ˈluː.sɪd/",
            partOfSpeech: "adjective",
            vietnameseMeaning: "sáng suốt, rõ ràng",
            exampleSentence: "A lucid explanation.",
            memoryLevelLabel: "Nhớ vững",
            cefrLevel: "C1"
        )
        let w3 = ScrollingoWidgetWordItem(
            id: UUID(),
            word: "thrive",
            ipa: "/θraɪv/",
            partOfSpeech: "verb",
            vietnameseMeaning: "phát triển mạnh",
            exampleSentence: "Plants thrive in sunlight.",
            memoryLevelLabel: "Thành thạo",
            cefrLevel: "B2"
        )

        let snapshot = ScrollingoWidgetDeckSnapshot(
            words: [w1, w2, w3],
            currentIndex: 0,
            isMeaningRevealed: false,
            preferences: prefs,
            streakDays: 9,
            isStreakProtected: true,
            freezeTokensRemaining: 1,
            todayGoalCompleted: 4,
            dailyWordGoal: 5,
            newCount: 10,
            familiarCount: 5,
            solidCount: 3,
            masteredCount: 2,
            dueReviewCount: 4,
            libraryWordsCount: 20,
            updatedAt: Date()
        )
        store.saveDeckSnapshot(snapshot, reloadTimelines: false)

        let loaded = store.loadDeckSnapshot()
        #expect(loaded.words.count == 3)
        #expect(loaded.activeWord.word == "resilient")
        #expect(loaded.preferences == prefs)
        #expect(loaded.streakDays == 9)
        #expect(loaded.isStreakProtected == true)

        // Legacy payload stays synced with active word
        let legacy = store.loadPayload()
        #expect(legacy.word == "resilient")
        #expect(legacy.todayGoalCompleted == 4)

        // Toggle flashcard meaning visibility
        let revealed = store.toggleMeaningVisibility(reloadTimelines: false)
        #expect(revealed.isMeaningRevealed == true)

        // Advance wraps forward and backward safely while resetting reveal state
        let afterNext = store.advanceWord(by: 1, reloadTimelines: false)
        #expect(afterNext.activeWord.word == "lucid")
        #expect(afterNext.isMeaningRevealed == false)

        let afterPrevWrap = store.advanceWord(by: -2, reloadTimelines: false)
        #expect(afterPrevWrap.activeWord.word == "thrive")

        // Timeline builds entries spaced cleanly by refreshInterval (30 min)
        let anchor = Date(timeIntervalSince1970: 1_700_000_000)
        let entries = ScrollingoSharedWidgetStore.buildTimelineEntries(from: loaded, now: anchor, maxEntries: 5)
        #expect(entries.count == 3)
        #expect(entries[0].snapshot.activeWord.word == "resilient")
        #expect(entries[1].snapshot.activeWord.word == "lucid")
        #expect(entries[2].snapshot.activeWord.word == "thrive")
        #expect(Int(entries[1].date.timeIntervalSince(entries[0].date)) == 30 * 60)
    }

    @Test("ScrollingoDeepLinkRouter parses Home Screen widget & notification URLs accurately")
    func testDeepLinkRouterParsing() {
        let wordUUID = UUID()
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://home")!) == .home)
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://limits")!) == .limits)
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://settings")!) == .settings)
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://widget-setup")!) == .widgetSetup)
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://study")!) == .study)
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://quick-audio")!) == .quickAudio)
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "vocabshield://challenge")!) == .challenge)
        #expect(
            ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://word/\(wordUUID.uuidString)?term=lucid")!)
                == .word(id: wordUUID, term: "lucid")
        )
        #expect(
            ScrollingoDeepLinkRouter.parse(URL(string: "scrollingo://word/resilience")!)
                == .word(id: nil, term: "resilience")
        )
        #expect(ScrollingoDeepLinkRouter.parse(URL(string: "https://example.com/home")!) == nil)
    }

    @Test("Widget trailingWeekdays, cleanMetaBadge & legacy JSON compatibility")
    func testWidgetTrailingWeekdaysAndCompatibility() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 10, minute: 0))!

        // Legacy JSON missing activeStudyDayKeys decodes cleanly without throwing
        let legacyJSON = """
        {
          "words": [
            {
              "id": "00000000-0000-0000-0000-000000000010",
              "word": "power",
              "ipa": "/ˈpaʊər/",
              "partOfSpeech": "verb",
              "vietnameseMeaning": "cấp năng lượng cho",
              "exampleSentence": "The pump is powered by a single panel.",
              "memoryLevelLabel": "Làm quen",
              "cefrLevel": "B1"
            }
          ],
          "currentIndex": 0,
          "isMeaningRevealed": false,
          "preferences": {
            "displayMode": "standard",
            "wordSource": "smartReview",
            "refreshInterval": 60
          },
          "streakDays": 3,
          "isStreakProtected": false,
          "freezeTokensRemaining": 2,
          "todayGoalCompleted": 2,
          "dailyWordGoal": 5,
          "newCount": 1,
          "familiarCount": 1,
          "solidCount": 0,
          "masteredCount": 0,
          "dueReviewCount": 1,
          "libraryWordsCount": 2,
          "updatedAt": 0
        }
        """
        let decoded = try JSONDecoder().decode(ScrollingoWidgetDeckSnapshot.self, from: Data(legacyJSON.utf8))
        #expect(decoded.activeStudyDayKeys.isEmpty)
        #expect(decoded.activeWord.cleanPartOfSpeechLabel == "Động từ")
        #expect(decoded.activeWord.cleanMetaBadge == "B1 · Động từ")

        // Fallback trailing weekdays when activeStudyDayKeys is empty (streak = 3, todayGoalCompleted = 2)
        let fallbackStrip = decoded.trailingWeekdays(count: 5, now: wednesday, calendar: calendar)
        #expect(fallbackStrip.map(\.weekdayLabel) == ["T7", "CN", "T2", "T3", "T4"])
        #expect(fallbackStrip.map(\.isCompleted) == [false, false, true, true, true])
        #expect(fallbackStrip.map(\.isToday) == [false, false, false, false, true])

        // Explicit activeStudyDayKeys override
        var explicit = decoded
        explicit.activeStudyDayKeys = ["2026-11-21", "2026-11-23"]
        explicit.todayGoalCompleted = 0
        let explicitStrip = explicit.trailingWeekdays(count: 5, now: wednesday, calendar: calendar)
        #expect(explicitStrip.map(\.id) == ["2026-11-21", "2026-11-22", "2026-11-23", "2026-11-24", "2026-11-25"])
        #expect(explicitStrip.map(\.isCompleted) == [true, false, true, false, false])
    }

    @Test("Hourly auto-rotation advances after 1 hour and preserves sub-hour schedule")
    func testHourlyAutoRotationAndTimelineHorizon() {
        #expect(ScrollingoWidgetPreferences.default.refreshInterval == .everyHour)

        let w1 = ScrollingoWidgetWordItem(id: UUID(), word: "alpha", ipa: "/ˈælfə/", vietnameseMeaning: "alpha")
        let w2 = ScrollingoWidgetWordItem(id: UUID(), word: "bravo", ipa: "/ˈbrɑːvəʊ/", vietnameseMeaning: "bravo")
        let w3 = ScrollingoWidgetWordItem(id: UUID(), word: "charlie", ipa: "/ˈtʃɑːli/", vietnameseMeaning: "charlie")

        let anchor = Date(timeIntervalSince1970: 1_800_000_000)
        let snapshot = ScrollingoWidgetDeckSnapshot(
            words: [w1, w2, w3],
            currentIndex: 0,
            preferences: ScrollingoWidgetPreferences(displayMode: .standard, wordSource: .smartReview, refreshInterval: .everyHour),
            updatedAt: anchor
        )

        // At +45m: still on w1 and updatedAt remains anchored at T0 so next swap occurs in 15m
        let at45Min = anchor.addingTimeInterval(45 * 60)
        let resolved45 = snapshot.resolvedSnapshot(at: at45Min)
        #expect(resolved45.activeWord.word == "alpha")
        #expect(resolved45.updatedAt == anchor)

        // At +60m: advances to w2
        let at60Min = anchor.addingTimeInterval(60 * 60)
        let resolved60 = snapshot.resolvedSnapshot(at: at60Min)
        #expect(resolved60.activeWord.word == "bravo")
        #expect(resolved60.updatedAt == at60Min)

        // At +3h: wraps cleanly through 3-word deck back to w1
        let at3Hours = anchor.addingTimeInterval(180 * 60)
        let resolved180 = snapshot.resolvedSnapshot(at: at3Hours)
        #expect(resolved180.activeWord.word == "alpha")
        #expect(resolved180.updatedAt == at3Hours)

        // Full 24h timeline generated from +45m aligns Entry 1 cleanly at T0 + 60m (+15m remaining)
        let horizon = ScrollingoSharedWidgetStore.buildTimelineEntries(
            from: snapshot,
            now: at45Min,
            maxEntries: 24,
            cycleFullHorizon: true
        )
        #expect(horizon.count == 24)
        #expect(horizon[0].date == at45Min)
        #expect(horizon[0].snapshot.activeWord.word == "alpha")
        #expect(horizon[1].date == at60Min)
        #expect(horizon[1].snapshot.activeWord.word == "bravo")
        #expect(horizon[2].date == anchor.addingTimeInterval(120 * 60))
        #expect(horizon[2].snapshot.activeWord.word == "charlie")
    }

    @MainActor
    @Test("Daily goal supports 20 words and main app bundle points to ScrollingoIcon")
    func testDailyGoal20AndScrollingoIconConfiguration() {
        let suiteName = "test.scrollingo.goal20.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(DailyGoalAndStreakService.supportedDailyGoals.contains(20))
        DailyGoalAndStreakService.setDailyWordGoal(20, defaults: defaults)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: defaults) == 20)
        DailyGoalAndStreakService.setDailyWordGoal(99, defaults: defaults)
        #expect(DailyGoalAndStreakService.currentDailyWordGoal(defaults: defaults) == 5)

        let bundleIconName = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconName") as? String
        if bundleIconName != nil {
            #expect(bundleIconName == "ScrollingoIcon")
        }
        if let bundleIcons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any],
           let primaryIcon = bundleIcons["CFBundlePrimaryIcon"] as? [String: Any],
           let iconFiles = primaryIcon["CFBundleIconFiles"] as? [String] {
            #expect(iconFiles.contains("ScrollingoIcon60x60"))
            #expect(!iconFiles.contains("AppIcon60x60"))
        }
        #expect(FileManager.default.fileExists(
            atPath: Bundle.main.bundleURL.appendingPathComponent("Assets.car").path
        ))
        #expect(!FileManager.default.fileExists(
            atPath: Bundle.main.bundleURL.appendingPathComponent("AppIcon60x60@2x.png").path
        ))

        // Verify all UI & celebration sound effects and onboarding ambient loop synthesize valid non-silent RIFF/WAVE headers & 6 mascot moods exist
        for uiEffect in SoundEffectType.allCases {
            let wav = AudioService.synthesizeToneWAVData(for: uiEffect)
            #expect(wav.count > 44)
            #expect(String(data: wav.prefix(4), encoding: .ascii) == "RIFF")
            #expect(String(data: wav.subdata(in: 8..<12), encoding: .ascii) == "WAVE")
        }
        let ambientWav = AudioService.synthesizeOnboardingAmbientWAVData()
        #expect(ambientWav.count > 44)
        #expect(String(data: ambientWav.prefix(4), encoding: .ascii) == "RIFF")
        #expect(String(data: ambientWav.subdata(in: 8..<12), encoding: .ascii) == "WAVE")
        #expect(ScrollingoMascotMood.allCases.count == 6)
    }
}
