import Foundation
import SwiftData
import Testing
@testable import VocabShield

private final class SprintBMockMonitoringBackend: MonitoringBackend {
    var isAuthorized: Bool = true
    var activeActivities: Set<String> = []
    var startedRewards: [(activityName: String, eventName: String, seconds: Int)] = []
    var startedEmergencyCount: Int = 0
    var stoppedActivities: [String] = []

    func registeredActivityNames() -> Set<String> {
        activeActivities
    }

    func startLimitMonitoring(_ configuration: MonitoringConfiguration) throws {
        activeActivities.insert(MonitoringConfiguration.activityName)
    }

    func startRewardMonitoring(seconds: Int, tokensData: [Data], eventName: String, activityName: String) throws {
        activeActivities.insert(activityName)
        startedRewards.append((activityName, eventName, seconds))
    }

    func startEmergencyMonitoring(durationSeconds: Int) throws {
        startedEmergencyCount += 1
        activeActivities.insert(ScreenTimeConstants.emergencyActivityRawName)
    }

    func stopMonitoring(activities: [String]) {
        stoppedActivities.append(contentsOf: activities)
        for act in activities {
            activeActivities.remove(act)
        }
    }
}

@Suite("Sprint B — Learning Core, Audio & Screen Time Tests")
struct SprintBLearningAudioScreenTimeTests {

    @Test("B1/B2: Flashcard 3D face transform keeps visible face unmirrored (0 deg)")
    func testB1B2_FlashcardFaceTransformNeverMirrorsVisibleFace() {
        let cases: [(isFlipped: Bool, isFrontShowingMeaning: Bool, expectedShowingMeaning: Bool)] = [
            (false, false, false),
            (true, false, true),
            (false, true, true),
            (true, true, false)
        ]

        for testCase in cases {
            let transform = QuickAudioReviewEngine.flashcardFaceTransform(
                isFlipped: testCase.isFlipped,
                isFrontShowingMeaning: testCase.isFrontShowingMeaning
            )
            #expect(transform.showingMeaningFace == testCase.expectedShowingMeaning)
            if transform.showingMeaningFace {
                #expect(transform.meaningRotationDegrees == 0)
                #expect(abs(transform.termRotationDegrees) == 180)
            } else {
                #expect(transform.termRotationDegrees == 0)
                #expect(abs(transform.meaningRotationDegrees) == 180)
            }
        }
    }

    @Test("B3: Audio recording format validator rejects 0 Hz / 0 channel / non-finite formats")
    func testB3_AudioRecordingFormatValidationRejectsZeroSampleRateAndChannels() {
        #expect(AudioService.isValidRecordingFormat(sampleRate: 0, channelCount: 1) == false)
        #expect(AudioService.isValidRecordingFormat(sampleRate: 44_100, channelCount: 0) == false)
        #expect(AudioService.isValidRecordingFormat(sampleRate: -48_000, channelCount: 1) == false)
        #expect(AudioService.isValidRecordingFormat(sampleRate: .nan, channelCount: 1) == false)
        #expect(AudioService.isValidRecordingFormat(sampleRate: .infinity, channelCount: 1) == false)

        #expect(AudioService.isValidRecordingFormat(sampleRate: 44_100, channelCount: 1) == true)
        #expect(AudioService.isValidRecordingFormat(sampleRate: 48_000, channelCount: 2) == true)
    }

    @MainActor
    @Test("B4: SRSEngine bounds clamp and deepSentenceBuilder cannot bypass speaking mastery")
    func testB4_SRSEngineBoundsClampAndDeepSentenceBuilderDoesNotFakeSpeakingMastery() throws {
        let srs = SRSEngine()

        // Bounds safety for out-of-range levels
        let clampedHint = srs.calculateNextReview(currentLevel: 99, result: .correctWithHint)
        #expect(clampedHint.nextLevel == 5)
        #expect(clampedHint.intervalDays == 15)

        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: VocabularyWord.self, VocabularyTopic.self, ReviewRecord.self,
            configurations: config
        )
        let context = container.mainContext

        let word = VocabularyWord(
            word: "resilient",
            partOfSpeech: "adjective",
            ipa: "/rɪˈzɪliənt/",
            vietnameseMeaning: "kiên cường",
            learningStatusRaw: "reviewing",
            repetitionLevel: 4,
            intervalDays: 3,
            speakingPassed: false,
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            spacedRecallSuccessCount: 2
        )
        context.insert(word)

        let deepOutcome = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .deepSentenceBuilder,
            result: .correctFirstTry,
            userResponse: "She is a resilient leader."
        )
        #expect(deepOutcome.record.stageRaw == LearningStageType.writing.rawValue)
        #expect(word.isSpeakingPassed == false)
        #expect(word.memoryLevel == .solid)

        let hintSpeakOutcome = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .speaking,
            result: .correctWithHint,
            hintLevel: 1,
            userResponse: "resilient"
        )
        #expect(hintSpeakOutcome.newLevel == .solid)
        #expect(word.isSpeakingPassed == false)

        let realSpeakOutcome = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .speaking,
            result: .correctFirstTry,
            userResponse: "resilient"
        )
        #expect(word.isSpeakingPassed == true)
        #expect(realSpeakOutcome.newLevel == .solid) // Phát âm được tách khỏi điều kiện cứng Mastered (§6)

        word.recordDistinctRecallContext("ctx-initial")
        let spacedClozeOutcome = srs.applyLearningAttempt(
            to: word,
            exerciseKind: .recallCloze,
            result: .correctFirstTry,
            userResponse: "resilient",
            at: Date().addingTimeInterval(86400 * 4),
            sessionID: UUID(),
            contextFingerprint: "ctx-second"
        )
        #expect(spacedClozeOutcome.newLevel == .mastered)
        #expect(word.memoryLevel == .mastered)
    }

    @Test("B5: ActiveLearningSessionSnapshot preserves resume metadata & retry shifts checkpoint index")
    func testB5_ActiveLearningSessionSnapshotPreservesInitialLevelsCheckpointAndRetryShift() throws {
        let wordID = UUID()
        let word = VocabularyWord(
            id: wordID,
            word: "adapt",
            partOfSpeech: "verb",
            ipa: "/əˈdæpt/",
            vietnameseMeaning: "thích nghi"
        )
        var queue = QuizEngine.buildContextualLearningQueue(for: [word], allPoolWords: [word], seed: 7)
        #expect(queue.count >= 2)

        var checkpointIdx: Int? = 1
        let firstItem = queue[0]
        let insertedAt = QuizEngine.reinsertContextualRetryItem(
            firstItem,
            into: &queue,
            currentIndex: 0,
            poolMeanings: ["thích nghi", "kiên cường", "linh hoạt", "bền bỉ"],
            poolEnglishTerms: ["adapt", "resilient", "flexible", "steady"]
        )
        #expect(insertedAt == 2)
        if let insertedAt, let cp = checkpointIdx, insertedAt <= cp {
            checkpointIdx = cp + 1
        }
        #expect(checkpointIdx == 1)

        // When inserted at or before checkpointIdx, checkpoint shifts by +1
        var earlierCheckpoint: Int? = 2
        if let insertedAt, let cp = earlierCheckpoint, insertedAt <= cp {
            earlierCheckpoint = cp + 1
        }
        #expect(earlierCheckpoint == 3)

        let snapshot = ActiveLearningSessionSnapshot(
            sessionID: UUID(),
            title: "Phiên kết hợp",
            modeRaw: "combined",
            orderedWordIDs: [wordID],
            familiarizationWordIDs: [wordID],
            familiarizationIndex: 0,
            isInFamiliarizationPhase: false,
            queue: queue,
            initialQueueCount: queue.count,
            currentIndex: 1,
            initialMemoryLevelsRaw: [wordID.uuidString: WordMemoryLevel.newWord.rawValue],
            resumeFamiliarizationAfterQuickCheck: true,
            checkpointStartQueueIndex: earlierCheckpoint,
            hasShownCheckpointGateInWave: true
        )
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(ActiveLearningSessionSnapshot.self, from: data)
        #expect(decoded.initialMemoryLevelsRaw[wordID.uuidString] == WordMemoryLevel.newWord.rawValue)
        #expect(decoded.resumeFamiliarizationAfterQuickCheck == true)
        #expect(decoded.checkpointStartQueueIndex == 3)
        #expect(decoded.hasShownCheckpointGateInWave == true)

        // Legacy JSON missing all Sprint B optional keys still decodes cleanly
        var rawDict = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        rawDict.removeValue(forKey: "initialMemoryLevelsRaw")
        rawDict.removeValue(forKey: "resumeFamiliarizationAfterQuickCheck")
        rawDict.removeValue(forKey: "checkpointStartQueueIndex")
        rawDict.removeValue(forKey: "hasShownCheckpointGateInWave")
        let legacyData = try JSONSerialization.data(withJSONObject: rawDict)
        let decodedLegacy = try JSONDecoder().decode(ActiveLearningSessionSnapshot.self, from: legacyData)
        #expect(decodedLegacy.initialMemoryLevelsRaw.isEmpty)
        #expect(decodedLegacy.resumeFamiliarizationAfterQuickCheck == false)
        #expect(decodedLegacy.checkpointStartQueueIndex == nil)
        #expect(decodedLegacy.hasShownCheckpointGateInWave == false)
    }

    @MainActor
    @Test("B6a: Multi-app reward monitoring keeps independent activities & supports late-night wraparound")
    func testB6a_MultiAppRewardActivitiesAndLateNightCrossMidnightSchedule() throws {
        let suiteName = "com.vocabshield.tests.reward.\(UUID().uuidString)"
        let testDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = SharedScreenTimeStore(suiteName: suiteName)
        let backend = SprintBMockMonitoringBackend()
        let coordinator = ScreenTimeMonitoringCoordinator(backend: backend, store: store)

        let tokenA = Data([0x01, 0xAA])
        let tokenB = Data([0x02, 0xBB])
        let outcomeA = coordinator.startRewardMonitoring(rewardSeconds: 2400, ruleID: "rule-a", tokenData: tokenA)
        let outcomeB = coordinator.startRewardMonitoring(rewardSeconds: 1800, ruleID: "rule-b", tokenData: tokenB)

        guard case .started = outcomeA, case .started = outcomeB else {
            Issue.record("Expected both per-rule reward monitors to start")
            return
        }

        let actA = ScreenTimeConstants.rewardActivityName(for: "rule-a")
        let actB = ScreenTimeConstants.rewardActivityName(for: "rule-b")
        #expect(backend.activeActivities.contains(actA))
        #expect(backend.activeActivities.contains(actB))
        #expect(ScreenTimeConstants.isRewardActivity(actA) == true)
        #expect(ScreenTimeConstants.isRewardActivity(actB) == true)
        #expect(!backend.stoppedActivities.contains(actA))

        // Late-night schedule (23:52:00) wraps past midnight rather than failing
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!
        let lateNight = utcCal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 23, minute: 52, second: 0))!
        let lateWindow = SystemMonitoringBackend.makeOneShotScheduleWindow(
            from: lateNight,
            minimumDurationSeconds: 2520,
            preferEndOfDayWhenSufficient: true,
            calendar: utcCal
        )
        #expect(lateWindow.start.hour == 23)
        #expect(lateWindow.end.hour == 0)

        let daytime = utcCal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 14, minute: 0, second: 0))!
        let dayWindow = SystemMonitoringBackend.makeOneShotScheduleWindow(
            from: daytime,
            minimumDurationSeconds: 2520,
            preferEndOfDayWhenSufficient: true,
            calendar: utcCal
        )
        #expect(dayWindow.end.hour == 23)
        #expect(dayWindow.end.minute == 59)
    }

    @Test("B6b: EmergencyExitManager persists across relaunch and restores suspended shields on expiry")
    func testB6b_EmergencyExitPersistenceAndAutoReapplyShields() throws {
        let suiteName = "com.vocabshield.tests.emergency.\(UUID().uuidString)"
        let testDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = SharedScreenTimeStore(suiteName: suiteName)
        let backend = SprintBMockMonitoringBackend()
        let t0 = Date()

        _ = store.upsertPendingChallenge(
            ruleID: "rule-emergency-1",
            tokenData: Data([0x11, 0x22, 0x33]),
            appDisplayName: "SocialApp",
            monitoringEventID: "com.vocabshield.limit.rule-emergency-1"
        )
        #expect(store.activePendingChallenges().count == 1)

        let firstLaunchManager = EmergencyExitManager(persistenceStore: store, backend: backend)
        #expect(firstLaunchManager.activateEmergency(currentTime: t0) == true)
        #expect(firstLaunchManager.remainingCountToday == 1)
        #expect(store.activePendingChallenges().isEmpty)
        #expect(backend.startedEmergencyCount == 1)
        #expect(backend.activeActivities.contains(ScreenTimeConstants.emergencyActivityRawName))

        // Simulate process termination & relaunch reading the same persisted store
        let relaunchedManager = EmergencyExitManager(persistenceStore: store, backend: backend)
        #expect(relaunchedManager.remainingCountToday == 1)
        #expect(relaunchedManager.isEmergencyActive == true)
        #expect(relaunchedManager.checkValidity(currentTime: t0.addingTimeInterval(5 * 60)) == true)

        // Expiry after 16 minutes clears active emergency and restores suspended challenges
        let afterExpiry = t0.addingTimeInterval(16 * 60)
        #expect(relaunchedManager.checkValidity(currentTime: afterExpiry) == false)
        #expect(relaunchedManager.isEmergencyActive == false)
        #expect(backend.stoppedActivities.contains(ScreenTimeConstants.emergencyActivityRawName))

        let restoredChallenges = store.activePendingChallenges()
        #expect(restoredChallenges.count == 1)
        #expect(restoredChallenges.first?.appLimitRuleID == "rule-emergency-1")
        #expect(restoredChallenges.first?.challengeStatus == .pending)
    }

    @Test("B6c: Shield unlock retry policy blocks skip/wrong bypass up to retry cap")
    func testB6c_ShieldUnlockRetryPolicyPreventsSkipBypassWithoutInfiniteLoop() {
        let word = VocabularyWord(
            word: "perseverance",
            partOfSpeech: "noun",
            ipa: "/ˌpɜːrsəˈvɪrəns/",
            vietnameseMeaning: "sự kiên trì"
        )
        var queue = QuizEngine.buildReviewOrShieldQuizQueue(for: [word], allPoolWords: [word], preferSilentShortMode: true, seed: 42)
        #expect(queue.count == 1)

        // Shield mode: attempt 1 skip -> not completed, retry attempt 2 inserted
        let p1 = QuizEngine.applyShieldUnlockRetryPolicy(
            for: queue[0],
            result: .revealed,
            isShieldUnlockMode: true,
            into: &queue,
            currentIndex: 0,
            poolMeanings: ["sự kiên trì", "nỗ lực", "tập trung", "bền vững"],
            poolEnglishTerms: ["perseverance", "effort", "focus", "steady"],
            maxUnlockAttempts: 3
        )
        #expect(p1.completedItem == false)
        #expect(p1.reinsertedAt == 1)
        #expect(queue.count == 2)
        #expect(queue[1].attemptNumber == 2)

        // Shield mode: attempt 2 incorrect -> not completed, retry attempt 3 inserted
        let p2 = QuizEngine.applyShieldUnlockRetryPolicy(
            for: queue[1],
            result: .incorrect,
            isShieldUnlockMode: true,
            into: &queue,
            currentIndex: 1,
            poolMeanings: ["sự kiên trì", "nỗ lực", "tập trung", "bền vững"],
            poolEnglishTerms: ["perseverance", "effort", "focus", "steady"],
            maxUnlockAttempts: 3
        )
        #expect(p2.completedItem == false)
        #expect(queue.count == 3)
        #expect(queue[2].attemptNumber == 3)

        // Shield mode: attempt 3 incorrect hits maxUnlockAttempts=3 -> terminates cleanly without infinite loop
        let p3 = QuizEngine.applyShieldUnlockRetryPolicy(
            for: queue[2],
            result: .incorrect,
            isShieldUnlockMode: true,
            into: &queue,
            currentIndex: 2,
            poolMeanings: ["sự kiên trì", "nỗ lực", "tập trung", "bền vững"],
            poolEnglishTerms: ["perseverance", "effort", "focus", "steady"],
            maxUnlockAttempts: 3
        )
        #expect(p3.completedItem == true)
        #expect(p3.reinsertedAt == nil)
        #expect(queue.count == 3)

        // Practice mode (not shield unlock): skip immediately completes without retry insertion
        var practiceQueue = [queue[0]]
        let practicePolicy = QuizEngine.applyShieldUnlockRetryPolicy(
            for: practiceQueue[0],
            result: .revealed,
            isShieldUnlockMode: false,
            into: &practiceQueue,
            currentIndex: 0,
            poolMeanings: ["sự kiên trì"],
            poolEnglishTerms: ["perseverance"],
            maxUnlockAttempts: 3
        )
        #expect(practicePolicy.completedItem == true)
        #expect(practiceQueue.count == 1)
    }
}
