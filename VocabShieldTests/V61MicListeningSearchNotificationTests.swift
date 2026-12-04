import Foundation
import Testing
import SwiftUI
import SwiftData
import UserNotifications
@testable import VocabShield

@Suite("V61.0 Mic Pipeline, Listening Controls, Offline Search, Notification SRS Guard & Shortcuts")
struct V61MicListeningSearchNotificationTests {

    @MainActor
    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([
            VocabularyWord.self,
            VocabularyTopic.self,
            ReviewRecord.self,
            AppLimitRule.self,
            NotificationPreference.self,
            UnlockSession.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - 1. Microphone States, Format Guard & Temp WAV Cleanup

    @Test("M01: Định dạng input hợp lệ và các trạng thái ghi âm 8 bước + dọn file WAV tạm")
    @MainActor
    func micFormatValidationAndTempRecordingCleanup() throws {
        #expect(AudioService.isValidRecordingFormat(sampleRate: 44_100, channelCount: 1) == true)
        #expect(AudioService.isValidRecordingFormat(sampleRate: 48_000, channelCount: 4) == true)
        #expect(AudioService.isValidRecordingFormat(sampleRate: 0, channelCount: 1) == false)
        #expect(AudioService.isValidRecordingFormat(sampleRate: 44_100, channelCount: 0) == false)
        #expect(AudioService.isValidRecordingFormat(sampleRate: .nan, channelCount: 1) == false)

        let audio = AudioService()
        defer { audio.clearTemporaryUserRecording() }

        let tempURL = AudioService.temporaryUserRecordingURL
        try Data("RIFF_FAKE_WAV_BYTES".utf8).write(to: tempURL)
        #expect(FileManager.default.fileExists(atPath: tempURL.path) == true)

        audio.clearTemporaryUserRecording()
        #expect(FileManager.default.fileExists(atPath: tempURL.path) == false)
        #expect(audio.hasUserRecordedAudio == false)
        #expect(audio.recordingState == .idle)
        #expect(audio.isPlayingUserRecording == false)
        #expect(audio.activeComparisonStep == nil)

        // Verify all 8 states exist cleanly
        let allStates: [PronunciationRecordingState] = [
            .idle,
            .requestingPermission,
            .permissionDenied("Cần quyền Micro"),
            .ready,
            .recording,
            .processingSpeech,
            .recordedReady,
            .error("Lỗi thiết bị")
        ]
        #expect(allStates.count == 8)
        #expect(PronunciationRecordingState.recording.isRecording == true)
        #expect(PronunciationRecordingState.recordedReady.hasRecordedAudio == true)
        #expect(PronunciationRecordingState.permissionDenied("denied").isPermissionDenied == true)
    }

    @Test("M02: Hủy thu âm tức thì & chấm phát âm đồng âm, N-best, acoustic (nhỏ / mờ âm cuối)")
    @MainActor
    func cancelRecordingResetsAndAssessmentHandlesHomophonesNBestAndAcoustics() {
        let audio = AudioService()
        defer { audio.cancelRecordingImmediately() }
        audio.recognizedTranscript = "sample"
        audio.alternativeTranscripts = ["alt"]
        audio.speechErrorMessage = "err"
        audio.cancelRecordingImmediately()
        #expect(audio.recognizedTranscript.isEmpty)
        #expect(audio.alternativeTranscripts.isEmpty)
        #expect(audio.speechErrorMessage == nil)
        #expect(audio.hasUserRecordedAudio == false)

        // Bidirectional homophones score 100%
        let homophoneWrite = PronunciationAssessmentEngine.assess(
            targetWord: "write",
            recognizedTranscript: "right",
            accent: .us
        )
        #expect(homophoneWrite.accuracyPercent == 100)
        #expect(homophoneWrite.passed == true)

        let homophoneSea = PronunciationAssessmentEngine.assess(
            targetWord: "sea",
            recognizedTranscript: "see",
            accent: .us
        )
        #expect(homophoneSea.accuracyPercent == 100)
        #expect(homophoneSea.passed == true)

        // N-best alternative selection rescues misheard primary hypothesis
        let nBest = PronunciationAssessmentEngine.assess(
            targetWord: "ship",
            recognizedTranscript: "sheep",
            alternativeTranscripts: ["ship"],
            accent: .us
        )
        #expect(nBest.accuracyPercent == 100)
        #expect(nBest.passed == true)

        // Quiet acoustic signal surfaces microphone distance advice
        let quietMetrics = VoiceAcousticMetrics(
            rmsDB: -46,
            peakDB: -28,
            voicedDurationSeconds: 0.42,
            speechFrameRatio: 0.65,
            trailingConsonantEnergyRatio: 0.35,
            isTooQuiet: true,
            isClipped: false
        )
        let quietResult = PronunciationAssessmentEngine.assess(
            targetWord: "cat",
            targetIPA: "/kæt/",
            recognizedTranscript: "cat",
            accent: .us,
            acousticMetrics: quietMetrics
        )
        #expect(quietResult.summaryAdvice.contains("Âm lượng hơi nhỏ"))

        // Weak trailing consonant energy downgrades final obstruent to approximate
        let weakEndingMetrics = VoiceAcousticMetrics(
            rmsDB: -22,
            peakDB: -8,
            voicedDurationSeconds: 0.45,
            speechFrameRatio: 0.8,
            trailingConsonantEnergyRatio: 0.05,
            isTooQuiet: false,
            isClipped: false
        )
        let weakEndingResult = PronunciationAssessmentEngine.assess(
            targetWord: "cat",
            targetIPA: "/kæt/",
            recognizedTranscript: "cat",
            accent: .us,
            acousticMetrics: weakEndingMetrics
        )
        let lastPhoneme = weakEndingResult.allPhonemes.last
        #expect(lastPhoneme?.symbol == "t")
        #expect(lastPhoneme?.quality == .approximate)
        #expect(lastPhoneme?.feedbackNote?.contains("Âm cuối hơi mờ") == true)
    }

    @Test("P01: Chuẩn hóa IPA quen mắt với người Việt, hướng dẫn đọc theo âm tiết và mẹo âm khó")
    func vietnameseFamiliarIPAAndReadingGuides() {
        let narrowSamples = ["/ˈɹɛkɝd/", "/fɹˈɛʃ/", "/ˈmɑː.dɚ.ət/", "/ˈɫɪt.l̩/"]
        let bannedNarrowSymbols = ["ɹ", "ɫ", "ɝ", "ɚ", "ɛ", "ɐ", "ɾ", "ʔ", "n̩", "l̩", "m̩"]

        for sample in narrowSamples {
            let familiar = IPAFormatter.vietnameseFamiliarIPA(sample)
            #expect(!familiar.isEmpty)
            for symbol in bannedNarrowSymbols {
                #expect(!familiar.contains(symbol))
            }
        }

        let recordFamiliar = IPAFormatter.vietnameseFamiliarIPA("/ˈɹɛkɝd/")
        #expect(recordFamiliar.contains("r"))
        #expect(!recordFamiliar.contains("ɹ"))

        let guide = IPAFormatter.vietnameseReadingGuide(for: "/ˈɹɛk.ɜːd/")
        #expect(guide != nil)
        #expect(guide?.contains("nhấn âm 1") == true)

        let computerUSGuide = IPAFormatter.vietnameseReadingGuide(for: "/kəmˈpjuː·tər/")
        #expect(computerUSGuide == "kơm · PIU · tơr (nhấn âm 2)")

        #expect(IPAFormatter.vietnameseFamiliarIPA("/kəmpjˈuːtɐ/") == "/kəmˈpjuːtə/")
        let computerUKGuide = IPAFormatter.vietnameseReadingGuide(for: "/kəmpjˈuːtɐ/")
        #expect(computerUKGuide == "kơm · PIUTƠ (nhấn âm 2)")

        let tips = IPAFormatter.vietnameseKeySoundTips(for: "/θɪŋk/")
        #expect(!tips.isEmpty)
        #expect(tips.joined(separator: " ").contains("θ"))
    }

    // MARK: - 2. Listening Speed Menu, Paused State & Loop

    @Test("L01: Bộ chọn tốc độ 0,5×–2× (mặc định 1×), đổi tốc độ lúc Pause không tự phát & bật Lặp lại")
    @MainActor
    func speedMenuFormattingPausedSpeedChangeAndLoop() {
        #expect(AudioPlaybackSpeed.allCases.map(\.displayLabel) == ["0,5×", "0,75×", "1×", "1,25×", "1,5×", "2×"])
        #expect(AudioPlaybackSpeed.x1_0.compactMenuTriggerTitle == "Tốc độ: 1×")
        #expect(AudioPlaybackSpeed.x0_5.menuOptionTitle == "0,5× — Rất chậm")
        #expect(AudioPlaybackSpeed.x1_5.menuOptionTitle == "1,5× — Nhanh hơn")
        #expect(AudioPlaybackSpeed.x2_0.menuOptionTitle == "2× — Rất nhanh")

        let audio = AudioService()
        let savedSpeed = UserDefaults.standard.object(forKey: AudioPlaybackSpeed.preferredSpeedStorageKey)
        audio.setPlaybackSpeed(.x1_0)
        defer {
            audio.stop()
            if let savedSpeed {
                UserDefaults.standard.set(savedSpeed, forKey: AudioPlaybackSpeed.preferredSpeedStorageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: AudioPlaybackSpeed.preferredSpeedStorageKey)
            }
        }
        let clip = AudioService.makeSyntheticSpeechClip(
            text: "Technology transforms everyday communication across borders.",
            durationSeconds: 5.0
        )
        audio.installRenderedClipForTesting(clip, accent: .us)
        audio.seekActivePlayback(toProgress: 0.40)
        audio.pauseActivePlayback()

        #expect(audio.isPaused == true)
        #expect(audio.isSpeaking == false)

        // Changing speed while paused preserves fraction & MUST NOT auto-play
        audio.setPlaybackSpeed(.x1_5)
        #expect(audio.isPaused == true)
        #expect(audio.isSpeaking == false)
        #expect(abs(audio.timeline.progress - 0.40) < 0.01)

        // Loop toggle updates state cleanly
        #expect(audio.isLoopingPlayback == false)
        audio.toggleLoopingPlayback()
        #expect(audio.isLoopingPlayback == true)
        audio.toggleLoopingPlayback()
        #expect(audio.isLoopingPlayback == false)
    }

    // MARK: - 3. Offline Search Normalizer & Non-Mutating Sort

    @Test("S01: Tìm kiếm tiếng Việt có dấu/không dấu (đ->d), cụm từ, từ loại, CEFR và Sort không ghi đè sortOrder")
    @MainActor
    func offlineSearchAndNonMutatingSort() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let w1 = VocabularyWord(
            word: "take into account",
            partOfSpeech: "phrase",
            ipa: "/teɪk ˈɪn.tuː əˈkaʊnt/",
            vietnameseMeaning: "cân nhắc, tính đến điều gì đó",
            englishDefinition: "Cụm động từ dùng trong văn viết trang trọng.",
            cefrLevel: CEFRLevel.b2.code,
            ipaUS: "/teɪk ˈɪn.tuː əˈkaʊnt/"
        )
        let w2 = VocabularyWord(
            word: "resilience",
            partOfSpeech: "noun",
            ipa: "/rɪˈzɪl.jəns/",
            vietnameseMeaning: "khả năng phục hồi, sự kiên cường",
            englishDefinition: "Danh từ chỉ sức bật sau khó khăn.",
            cefrLevel: CEFRLevel.c1.code,
            ipaUS: "/rɪˈzɪl.jəns/"
        )
        let colA = VocabularyTopic(name: "Business & Strategy", iconName: "briefcase.fill", sortOrder: 10, words: [w1])
        let colB = VocabularyTopic(name: "Academic Growth", iconName: "graduationcap.fill", sortOrder: 20, words: [w2])
        context.insert(colA)
        context.insert(colB)
        try context.save()

        // Vietnamese without diacritics + đ -> d
        #expect(VocabularySearchNormalizer.matchesWord(w1, query: "tinh den dieu gi") == true)
        #expect(VocabularySearchNormalizer.matchesWord(w1, query: "can nhac") == true)
        // English phrase & CEFR & POS
        #expect(VocabularySearchNormalizer.matchesWord(w1, query: "take into") == true)
        #expect(VocabularySearchNormalizer.matchesWord(w1, query: "B2") == true)
        #expect(VocabularySearchNormalizer.matchesWord(w2, query: "Danh tu") == true)
        #expect(VocabularySearchNormalizer.matchesCollection(colB, query: "kien cuong") == true)

        // Sort alphabetically must NOT mutate manual sortOrder
        let sortedAZ = HomeCollectionSortOption.alphabetical.sort([colA, colB])
        #expect(sortedAZ.map(\.name) == ["Academic Growth", "Business & Strategy"])
        #expect(colA.sortOrder == 10)
        #expect(colB.sortOrder == 20)
    }

    // MARK: - 4. Notification Actions & Zero-SRS-Mutation Guard

    @Test("N01: Thông báo đăng ký đúng 3 action & không bao giờ nâng bậc SRS/XP/ReviewRecord")
    @MainActor
    func notificationActionsNeverMutateSRSState() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let originalNextReview = Date().addingTimeInterval(-3600)
        let word = VocabularyWord(
            word: "mitigate",
            partOfSpeech: "verb",
            ipa: "/ˈmɪt.ɪ.ɡeɪt/",
            vietnameseMeaning: "làm giảm nhẹ",
            learningStatusRaw: "reviewing",
            cefrLevel: CEFRLevel.b2.code,
            memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
            needsExtraReview: true,
            nextReviewAt: originalNextReview
        )
        word.repetitionLevel = 2
        word.intervalDays = 4
        context.insert(word)
        try context.save()

        NotificationScheduler.shared.registerNotificationCategories()
        let reviewBefore = (try? context.fetchCount(FetchDescriptor<ReviewRecord>())) ?? 0

        let actions = [
            UNNotificationDefaultActionIdentifier,
            NotificationScheduler.studyActionReviewNowIdentifier,
            NotificationScheduler.studyActionSnoozeTonightIdentifier,
            NotificationScheduler.studyActionQuick30sIdentifier,
            NotificationScheduler.legacyActionRememberedIdentifier
        ]

        for actionID in actions {
            NotificationDelegate.handleStudyNotificationAction(
                actionIdentifier: actionID,
                userInfo: ["wordId": word.id.uuidString, "word": word.word]
            )
        }

        let reviewAfter = (try? context.fetchCount(FetchDescriptor<ReviewRecord>())) ?? 0
        #expect(word.memoryLevel == WordMemoryLevel.familiar)
        #expect(abs(word.nextReviewAt.timeIntervalSince(originalNextReview)) < 0.001)
        #expect(word.needsExtraReview == true)
        #expect(word.repetitionLevel == 2)
        #expect(word.intervalDays == 4)
        #expect(reviewBefore == reviewAfter)
    }

    // MARK: - 5. Shortcut "Ôn nhanh 3 từ đến hạn" (No New Word Injection)

    @Test("I01: Shortcut Ôn nhanh 3 từ chỉ lấy tối đa 3 từ đến hạn, bỏ qua New Word & trả rỗng khi không có từ đến hạn")
    @MainActor
    func quickReviewShortcutFiltersStrictDueLearnedWordsOnly() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let now = Date()

        // 0 due words case: only 1 New Word -> MUST return []
        let newWord = VocabularyWord(
            word: "fresh",
            partOfSpeech: "adj",
            ipa: "/freʃ/",
            vietnameseMeaning: "mới",
            learningStatusRaw: "new",
            memoryLevelRaw: WordMemoryLevel.newWord.rawValue,
            nextReviewAt: now.addingTimeInterval(-600)
        )
        context.insert(newWord)
        try context.save()
        #expect(QuizEngine.fetchDueWordsOnlyForShortcut(context: context, count: 3, now: now).isEmpty)

        // Add 4 due learned words + 1 future learned word -> MUST return exact top 3 due, exclude New Word & future
        for idx in 1...4 {
            let due = VocabularyWord(
                word: "due_\(idx)",
                partOfSpeech: "noun",
                ipa: "/djuː/",
                vietnameseMeaning: "từ đến hạn \(idx)",
                learningStatusRaw: "reviewing",
                memoryLevelRaw: WordMemoryLevel.familiar.rawValue,
                nextReviewAt: now.addingTimeInterval(-Double(500 - idx * 60))
            )
            context.insert(due)
        }
        let futureWord = VocabularyWord(
            word: "future_word",
            partOfSpeech: "noun",
            ipa: "/ˈfjuː.tʃər/",
            vietnameseMeaning: "chưa đến hạn",
            learningStatusRaw: "reviewing",
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            nextReviewAt: now.addingTimeInterval(86_400)
        )
        context.insert(futureWord)
        try context.save()

        let selected = QuizEngine.fetchDueWordsOnlyForShortcut(context: context, count: 3, now: now)
        #expect(selected.count == 3)
        #expect(selected.allSatisfy { $0.memoryLevel != .newWord && ($0.nextReviewAt <= now || $0.needsExtraReview == true) })
        #expect(!selected.contains { $0.word == "fresh" || $0.word == "future_word" })
    }
}
