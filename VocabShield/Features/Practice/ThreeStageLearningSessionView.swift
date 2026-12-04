import SwiftUI
import SwiftData

// MARK: - V29.0 Session Progress & Formatting Helper
public enum QuizSessionMetrics {
    public static func progressRatio(completedUniqueCount: Int, totalUniqueCount: Int) -> Double {
        guard totalUniqueCount > 0 else { return 0 }
        return max(0.0, min(1.0, Double(completedUniqueCount) / Double(totalUniqueCount)))
    }

    public static func formatStudyDuration(seconds: Int) -> String {
        QuizCompletionSummaryView.formatDuration(seconds)
    }
}

// MARK: - V30.0 Contextual Learning, Review & Optional Deep Speaking Session View

public typealias ContextualLearningSessionView = ThreeStageLearningSessionView

public enum LearningSessionMode: String, Codable, Sendable {
    case newWords
    case combined
    case review
    case listeningPractice
}

/// Màn hình học chính:
/// - `.newWords`: Làm quen (ngữ cảnh + "Tôi biết từ này rồi") -> Nhận diện -> Tự nhớ -> Kết quả (không đòi micro).
/// - `.combined`: Buổi học kết hợp xen kẽ từ mới + từ cũ đến hạn trong cùng phiên.
/// - `.review`: Ôn từ đến hạn / bổ sung bằng câu ngắn im lặng; khi rỗng hiện "Bạn chưa có từ để ôn" và dẫn về lượt học đầu tiên.
public struct ThreeStageLearningSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    @AppStorage("showIPADuringQuiz") private var showIPADuringQuiz: Bool = true
    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue

    private let targetWords: [VocabularyWord]
    private let initialDueReviewWords: [VocabularyWord]
    private let sessionTitle: String
    private let mode: LearningSessionMode
    private let preferredCEFRLevel: CEFRLevel?
    private let scopeCollectionID: UUID?
    private let resumeSnapshot: ActiveLearningSessionSnapshot?
    private let onRequestFirstNewWordLesson: (() -> Void)?

    @State private var sessionID: UUID = UUID()
    @State private var orderedSessionWords: [VocabularyWord] = []
    @State private var sessionPoolWords: [VocabularyWord] = []
    @ObservedObject private var audioService = AudioService.shared

    private let srsEngine = SRSEngine()
    @State private var sessionSeed: UInt64 = UInt64.random(in: 1...999_999)
    @State private var interludeTransitionTask: Task<Void, Never>? = nil

    @State private var familiarizationWords: [VocabularyWord] = []
    @State private var familiarizationIndex: Int = 0
    @State private var isInFamiliarizationPhase: Bool = false
    @State private var resumeFamiliarizationAfterQuickCheck: Bool = false

    @State private var contextualQueue: [ContextualExerciseItem] = []

    @State private var initialQueueCount: Int = 0
    @State private var currentIndex: Int = 0
    @State private var sessionState: QuizSessionState = .loading
    @State private var isEmptyReviewState: Bool = false

    // Input states
    @State private var selectedMultipleChoiceOption: String? = nil
    @State private var writingInput: String = ""
    @State private var listeningAudioErrorText: String? = nil
    @State private var currentUsedHint: HintLevel = .none
    @State private var currentPronunciationAssessment: PronunciationAssessmentResult? = nil

    // Kết quả đánh giá & Luồng chuyển chặng liên hoàn
    @State private var currentItemResult: ReviewResultType = .correctFirstTry
    @State private var currentItemPassed: Bool = false
    @State private var currentItemNeedsExtraReview: Bool = false
    @State private var consecutiveCorrectStreak: Int = 0
    @State private var showCheckpointIntroGate: Bool = false
    @State private var hasShownCheckpointGateInWave: Bool = false
    @State private var checkpointStartQueueIndex: Int? = nil
    @State private var showStreakMilestoneInterlude: Bool = false
    @State private var showMotivatorInterlude: Bool = false
    @State private var hasShownStreakInSession: Bool = false
    @State private var initialMemoryLevels: [UUID: WordMemoryLevel] = [:]
    @State private var wordQuestionStats: [UUID: (correct: Int, total: Int)] = [:]
    @State private var completedItemIDs: Set<UUID> = []
    @State private var submittedItemIDs: Set<UUID> = []
    @State private var sessionNewWordIDs: Set<UUID> = []
    @State private var sessionDueReviewWordIDs: Set<UUID> = []
    @State private var familiarizedWordIDs: Set<UUID> = []
    @State private var independentRecalledWordIDs: Set<UUID> = []
    @State private var learnedNewWordIDs: Set<UUID> = []
    @State private var reviewedDueWordIDs: Set<UUID> = []
    @State private var extraReviewWordIDs: Set<UUID> = []
    @State private var wordSessionFailCounts: [UUID: Int] = [:]
    @State private var totalCorrectSteps: Int = 0
    @State private var answeredQuestionsCount: Int = 0
    @State private var sessionStartedAt: Date = Date()
    @State private var sessionCompletedAt: Date? = nil
    @State private var currentItemShownAt: Date = Date()
    @State private var showClozeTranslationHint: Bool = false
    @AppStorage(AudioPlaybackSpeed.preferredSpeedStorageKey) private var preferredSpeedRaw: Double = Double(AudioPlaybackSpeed.x1_0.rawValue)
    @State private var sessionContextHistory = SessionContextHistory()
    @State private var lastEvaluationOutcome: AnswerEvaluationOutcome? = nil

    @FocusState private var isWritingFieldFocused: Bool

    public init(
        words: [VocabularyWord],
        dueReviewWords: [VocabularyWord] = [],
        title: String = "Học từ mới",
        mode: LearningSessionMode = .newWords,
        preferredCEFRLevel: CEFRLevel? = nil,
        scopeCollectionID: UUID? = nil,
        resumeSnapshot: ActiveLearningSessionSnapshot? = nil,
        onRequestFirstNewWordLesson: (() -> Void)? = nil
    ) {
        self.targetWords = words
        self.initialDueReviewWords = dueReviewWords
        self.sessionTitle = title
        self.mode = mode
        self.preferredCEFRLevel = preferredCEFRLevel
        self.scopeCollectionID = scopeCollectionID
        self.resumeSnapshot = resumeSnapshot
        self.onRequestFirstNewWordLesson = onRequestFirstNewWordLesson
    }

    private var preferredCollectionName: String? {
        let collectionNames = Set((orderedSessionWords.isEmpty ? targetWords : orderedSessionWords).flatMap { $0.topics.map(\.name) })
        if collectionNames.count == 1 {
            return collectionNames.first
        }
        return nil
    }

    private var currentContextualItem: ContextualExerciseItem? {
        guard currentIndex < contextualQueue.count else { return nil }
        return contextualQueue[currentIndex]
    }

    private var activeQueueCount: Int {
        contextualQueue.count
    }

    private var progressRatio: Double {
        QuizSessionMetrics.progressRatio(
            completedUniqueCount: completedItemIDs.count,
            totalUniqueCount: max(1, initialQueueCount)
        )
    }

    private var stageShortTitle: String {
        guard let item = currentContextualItem else { return sessionTitle }
        if item.mode.isListening { return "Luyện nghe" }
        if item.mode.isSpeaking { return "Phát âm" }
        if item.isDueReviewItem || sessionDueReviewWordIDs.contains(item.wordID) {
            return "Ôn tập"
        }
        return "Từ mới"
    }

    private var canCheckCurrentStep: Bool {
        guard sessionState.canSubmitAnswer else { return false }
        guard let item = currentContextualItem else { return false }
        if item.mode.isSpeaking {
            return currentPronunciationAssessment != nil
        }
        if item.mode.isRecall {
            return !writingInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return selectedMultipleChoiceOption != nil
    }

    private var elapsedStudySeconds: Int {
        Int((sessionCompletedAt ?? Date()).timeIntervalSince(sessionStartedAt))
    }

    private var isAutomatedTestRun: Bool {
        CommandLine.arguments.contains("-test_quiz")
            || CommandLine.arguments.contains("-test_quiz_finish")
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    private var dynamicFeedbackHeadline: String {
        guard currentItemPassed else { return "Chưa đúng rồi!" }
        if consecutiveCorrectStreak >= 5 {
            return "Chà, đúng \(consecutiveCorrectStreak) câu liên tiếp! Mấy từ này phải sợ bạn luôn đấy"
        }
        if consecutiveCorrectStreak >= 3 {
            return "Bạn đang rất vào nhịp!"
        }
        if consecutiveCorrectStreak == 2 {
            return "Tuyệt vời!"
        }
        return "Chính xác!"
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                QuizPalette.canvasBackground.ignoresSafeArea()

                if isEmptyReviewState {
                    emptyReviewStateView
                } else if showStreakMilestoneInterlude {
                    SessionStreakMilestoneView(
                        streakDays: max(1, VocabularyStatisticsService.shared.snapshot.currentStreakDays),
                        onContinue: {
                            showStreakMilestoneInterlude = false
                            showMotivatorInterlude = true
                            interludeTransitionTask?.cancel()
                            interludeTransitionTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 950_000_000)
                                guard !Task.isCancelled else { return }
                                showMotivatorInterlude = false
                                launchNextContinuousWave()
                            }
                        }
                    )
                } else if showMotivatorInterlude {
                    SessionShortMotivatorView()
                } else if showCheckpointIntroGate {
                    CheckpointIntroGateView(
                        newWordCount: orderedSessionWords.filter { sessionNewWordIDs.contains($0.id) }.count,
                        oldReviewWordCount: orderedSessionWords.filter { sessionDueReviewWordIDs.contains($0.id) }.count,
                        questionCount: max(1, contextualQueue.count - currentIndex),
                        onStart: {
                            showCheckpointIntroGate = false
                            hasShownCheckpointGateInWave = true
                            if currentContextualItem?.mode.isRecall == true {
                                isWritingFieldFocused = true
                            }
                        },
                        onClose: {
                            audioService.stop()
                            persistSessionSnapshotIfNeeded()
                            dismiss()
                        }
                    )
                } else if isInFamiliarizationPhase && familiarizationIndex < familiarizationWords.count {
                    NewWordFamiliarizationView(
                        word: familiarizationWords[familiarizationIndex],
                        currentStep: familiarizationIndex,
                        totalSteps: familiarizationWords.count,
                        preferredCollectionName: preferredCollectionName,
                        audioService: audioService,
                        onClose: {
                            audioService.stop()
                            persistSessionSnapshotIfNeeded()
                            dismiss()
                        },
                        onContinue: {
                            audioService.stop()
                            advanceFamiliarization(for: familiarizationWords[familiarizationIndex])
                        },
                        onAlreadyKnow: {
                            audioService.stop()
                            handleAlreadyKnow(for: familiarizationWords[familiarizationIndex])
                        }
                    )
                } else {
                    switch sessionState {
                    case .loading:
                        VStack(spacing: 14) {
                            ProgressView()
                                .tint(QuizPalette.champagneGold)
                                .scaleEffect(1.2)
                            Text("Đang chuẩn bị bài học...")
                                .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .subheadline))
                                .foregroundStyle(QuizPalette.primaryInk)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    case .completed:
                        sessionSummaryView

                    case .error(let msg):
                        EmptyStateView(
                            icon: "books.vertical",
                            title: "Chưa có từ để học",
                            message: msg,
                            actionTitle: "Đóng"
                        ) {
                            dismiss()
                        }

                    case .answering, .checking, .correct, .incorrect, .skipped:
                        if let item = currentContextualItem {
                            if item.mode == .familiarization,
                               sessionState == .answering,
                               let introWord = wordObject(for: item.wordID) {
                                NewWordFamiliarizationView(
                                    word: introWord,
                                    currentStep: currentIndex,
                                    totalSteps: max(1, activeQueueCount),
                                    preferredCollectionName: preferredCollectionName,
                                    audioService: audioService,
                                    onClose: {
                                        audioService.stop()
                                        persistSessionSnapshotIfNeeded()
                                        dismiss()
                                    },
                                    onContinue: {
                                        audioService.stop()
                                        advanceInterleavedFamiliarization(item: item, word: introWord)
                                    },
                                    onAlreadyKnow: {
                                        audioService.stop()
                                        handleInterleavedAlreadyKnow(item: item, word: introWord)
                                    }
                                )
                            } else {
                                contextualStepBody(for: item)
                            }
                        } else {
                            emptyReviewStateView
                        }
                    }
                }
            }
            .navigationBarHidden(true)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: sessionState)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isInFamiliarizationPhase)
            .onAppear {
                sessionStartedAt = Date()
                initializeSessionIfNeeded()
            }
            .onDisappear {
                interludeTransitionTask?.cancel()
                interludeTransitionTask = nil
                audioService.stop()
                if (mode == .newWords || mode == .combined) && sessionState != .completed && !isEmptyReviewState {
                    persistSessionSnapshotIfNeeded()
                }
                VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            }
        }
    }

    // MARK: - Contextual Learning & Review Body

    private func contextualStepBody(for item: ContextualExerciseItem) -> some View {
        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
        let wordMatch = wordObject(for: item.wordID)
        let pronDesc = wordMatch?.lexicalPronunciationDescriptor()
        let verifiedBannerIPA = (accent == .us)
            ? (pronDesc?.isUSVerified == true ? pronDesc?.usIPA : nil)
            : (pronDesc?.isUKVerified == true ? pronDesc?.ukIPA : nil)
        let fallbackIPA = verifiedBannerIPA ?? (pronDesc != nil ? nil : (item.ipa.isEmpty ? nil : IPAFormatter.preserveSourceIPA(item.ipa, includeSlashes: true)))

        return VStack(spacing: 0) {
            QuizHeaderAndProgressView(
                stageTitle: stageShortTitle,
                currentStep: currentIndex + 1,
                totalSteps: activeQueueCount,
                progressRatio: progressRatio,
                emergencyTitle: nil,
                onEmergencyTap: nil,
                onClose: {
                    audioService.stop()
                    if mode == .newWords || mode == .combined {
                        persistSessionSnapshotIfNeeded()
                    }
                    dismiss()
                }
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if item.mode.isSpeaking {
                        contextualSpeakingView(for: item)
                    } else if item.mode.isListening {
                        contextualListeningView(for: item)
                    } else if item.mode.isRecall {
                        contextualRecallView(for: item)
                    } else {
                        contextualRecognitionView(for: item)
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            if sessionState.isShowingFeedback {
                let isLast = !resumeFamiliarizationAfterQuickCheck && (currentIndex + 1 >= contextualQueue.count)
                let expectedAnswerForBanner: String? = (item.mode == .recognitionMeaning || item.mode == .listeningChooseMeaning)
                    ? item.vietnameseMeaning
                    : item.expectedAnswer
                let resolvedCompletedSentence = item.completedSentence ?? wordMatch?.exampleSentence

                QuizFeedbackBanner(
                    isCorrect: currentItemPassed,
                    headline: dynamicFeedbackHeadline,
                    correctAnswerText: !currentItemPassed ? expectedAnswerForBanner : nil,
                    meaningSummaryText: "\(item.targetWord) · \(item.vietnameseMeaning)",
                    resolvedIPA: fallbackIPA,
                    showIPAAfterAnswer: showIPADuringQuiz,
                    completedSentence: resolvedCompletedSentence,
                    completedSentenceTranslation: item.completedSentenceTranslation,
                    highlightedAnswer: item.highlightedAnswerInSentence ?? item.expectedAnswer,
                    continueButtonTitle: isLast ? "Xem kết quả" : "Câu tiếp theo",
                    continueAccessibilityID: "three_stage_continue_button",
                    onSpeak: {
                        if (item.mode == .errorCorrectionChoice || item.mode == .passageContextChoice),
                           let sentence = resolvedCompletedSentence?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !sentence.isEmpty {
                            _ = audioService.speak(text: sentence, accent: accent, kind: .sentence)
                        } else {
                            _ = audioService.speak(text: item.targetWord, accent: accent)
                        }
                    },
                    onContinue: {
                        advanceToNextStep()
                    }
                )
            } else if sessionState == .answering {
                VStack {
                    QuizPrimaryActionButton(
                        title: item.mode.isListening ? "Kiểm tra đáp án" : "Kiểm tra",
                        isEnabled: canCheckCurrentStep
                    ) {
                        submitContextualItem(item)
                    }
                    .accessibilityIdentifier("three_stage_check_button")
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(QuizPalette.canvasBackground.ignoresSafeArea(edges: .bottom))
            }
        }
    }

    @ViewBuilder
    private func contextualRecognitionView(for item: ContextualExerciseItem) -> some View {
        if item.mode == .recognitionClozeChoice, let clozeText = item.clozeSentence, !clozeText.isEmpty {
            ClozeWordChipsExerciseView(
                promptTitle: item.promptTitle,
                vietnameseSentenceHint: item.exampleTranslation ?? item.vietnameseMeaning,
                clozeSentence: clozeText,
                options: item.multipleChoiceOptions,
                selectedOption: selectedMultipleChoiceOption,
                expectedAnswer: item.expectedAnswer,
                isShowingFeedback: sessionState.isShowingFeedback,
                isCorrectAnswer: currentItemPassed,
                isInteractive: sessionState.canSubmitAnswer
            ) { chosen in
                guard sessionState.canSubmitAnswer else { return }
                selectedMultipleChoiceOption = chosen
            }
        } else {
            let letters = ["A", "B", "C", "D"]
            let isShowingResult = sessionState.isShowingFeedback
            let hideIPA = item.mode.hidesTargetAndIPABeforeSubmit
            let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
            let resolved = wordObject(for: item.wordID)?.resolvedIPA(for: accent)
            let displayIPA = resolved?.text ?? (item.ipa.isEmpty ? nil : item.ipa)

            VStack(spacing: 16) {
                QuizQuestionPromptCard(
                    promptText: item.promptTitle,
                    mainDisplayText: item.questionDisplay,
                    ipaText: (!hideIPA && showIPADuringQuiz) ? displayIPA : nil,
                    partOfSpeech: hideIPA ? "" : item.partOfSpeech,
                    showSpeakButton: item.mode == .recognitionMeaning,
                    illustrationWord: item.showVisualHint ? wordObject(for: item.wordID) : nil,
                    hideTargetAndIPAForAccessibility: hideIPA,
                    onSpeak: {
                        _ = audioService.speak(text: item.targetWord, accent: accent)
                    }
                )
                .id(item.id)

                VStack(spacing: 10) {
                    ForEach(Array(item.multipleChoiceOptions.enumerated()), id: \.offset) { idx, option in
                        let prefixLetter = idx < letters.count ? letters[idx] : "•"
                        let isSelected = (selectedMultipleChoiceOption == option)
                        let state: QuizOptionVisualState = {
                            if isShowingResult {
                                let matchesExpected: Bool
                                if item.mode.expectsEnglishChoice {
                                    matchesExpected = QuizEngine.normalizeContextualAnswer(option) == QuizEngine.normalizeContextualAnswer(item.expectedAnswer)
                                } else {
                                    matchesExpected = QuizEngine.evaluateMultipleChoice(selectedOption: option, correctMeaning: item.expectedAnswer)
                                }
                                if matchesExpected {
                                    return .correct
                                }
                                if isSelected && !currentItemPassed {
                                    return .incorrect
                                }
                                return .neutral
                            }
                            return isSelected ? .selected : .neutral
                        }()

                        QuizMultipleChoiceOptionRow(
                            letter: prefixLetter,
                            text: option,
                            state: state,
                            isInteractive: sessionState.canSubmitAnswer
                        ) {
                            guard sessionState.canSubmitAnswer else { return }
                            selectedMultipleChoiceOption = option
                        }
                    }
                }
            }
        }
    }

    private func contextualListeningView(for item: ContextualExerciseItem) -> some View {
        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
        let audioText = item.audioPromptText ?? item.targetWord
        let audioKind: AudioPlaybackKind = (item.mode == .listeningSentenceChooseWord)
            ? .sentence
            : (audioText.contains(" ") ? .phrase : .word)
        let letters = ["A", "B", "C", "D"]
        let isShowingResult = sessionState.isShowingFeedback
        let promptHeadline: String = (item.mode == .listeningChooseMeaning)
            ? "Nghe phát âm và chọn nghĩa đúng"
            : item.promptTitle

        let listeningSpeed = AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw))
        let listeningSpeedBinding = Binding<AudioPlaybackSpeed>(
            get: { AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw)) },
            set: { newSpeed in preferredSpeedRaw = Double(newSpeed.rawValue) }
        )

        return VStack(spacing: 16) {
            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    Text(promptHeadline)
                        .font(AppTypography.exerciseQuestionPrompt)
                        .foregroundStyle(QuizPalette.primaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    HStack(spacing: 3) {
                        ForEach(PronunciationAccent.allCases) { optionAccent in
                            let selected = (accent == optionAccent)
                            Button {
                                AudioService.shared.playUISound(.uiSelect)
                                preferredAccentRaw = optionAccent.rawValue
                            } label: {
                                Text(optionAccent.shortLabel)
                                    .font(AppTypography.metadataLabel)
                                    .foregroundStyle(selected ? .white : QuizPalette.primaryInk)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(selected ? Theme.Colors.prepBlue : Color.clear)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Chọn giọng \(optionAccent.voiceOverName)")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(3)
                    .background(QuizPalette.mutedSurface)
                    .clipShape(Capsule())
                }

                SeekableAudioPlayerControlCard(
                    listeningTitle: isShowingResult ? "Nghe lại & theo dõi transcript" : "",
                    transcriptText: audioText,
                    translationText: isShowingResult ? (item.completedSentenceTranslation ?? item.exampleTranslation) : nil,
                    allowsTranscriptDisplay: isShowingResult,
                    accent: accent,
                    playbackSpeed: listeningSpeedBinding,
                    audioService: audioService,
                    isCompact: !isShowingResult && audioKind != .sentence,
                    onTogglePlayPause: {
                        let fb = audioService.toggleSeekablePlayPause(
                            text: audioText,
                            accent: accent,
                            kind: audioKind,
                            rateMultiplier: listeningSpeed.rawValue
                        )
                        listeningAudioErrorText = fb.succeeded ? nil : fb.errorMessage
                    },
                    onSeekProgress: { progress in
                        audioService.configurePreviewMetadata(for: audioText, rateMultiplier: listeningSpeed.rawValue)
                        audioService.seekActivePlayback(toProgress: progress)
                    }
                )

                if let fb = audioService.lastPlaybackFeedback, let notice = fb.fallbackNotice, fb.succeeded {
                    Text(notice)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.amberWarning)
                }
                if let err = listeningAudioErrorText {
                    Text(err)
                        .font(AppTypography.errorOrEmptyState)
                        .foregroundStyle(QuizPalette.wrongInk)
                        .multilineTextAlignment(.center)
                }

                if sessionState.canSubmitAnswer {
                    Button {
                        switchListeningToNonAudioFallback(item)
                    } label: {
                        Text("Không tiện nghe? Đổi sang dạng đọc chữ")
                            .font(AppTypography.secondaryButton)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .underline()
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("listening_fallback_no_audio_button")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(QuizPalette.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(QuizPalette.cardBorder, lineWidth: 1)
            )

            if item.mode == .listeningDictation {
                QuizWritingInputBox(
                    text: $writingInput,
                    focusBinding: $isWritingFieldFocused,
                    isEditable: sessionState.canSubmitAnswer,
                    feedbackState: sessionState.isShowingFeedback ? (currentItemPassed ? .correct : .incorrect) : .neutral,
                    accessibilityID: "listening_dictation_textfield"
                ) {
                    if canCheckCurrentStep {
                        submitContextualItem(item)
                    }
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(item.multipleChoiceOptions.enumerated()), id: \.offset) { idx, option in
                        let prefixLetter = idx < letters.count ? letters[idx] : "•"
                        let isSelected = (selectedMultipleChoiceOption == option)
                        let state: QuizOptionVisualState = {
                            if isShowingResult {
                                let matchesExpected = item.mode.expectsEnglishChoice
                                    ? (QuizEngine.normalizeContextualAnswer(option) == QuizEngine.normalizeContextualAnswer(item.expectedAnswer))
                                    : QuizEngine.evaluateMultipleChoice(selectedOption: option, correctMeaning: item.expectedAnswer)
                                if matchesExpected { return .correct }
                                if isSelected && !currentItemPassed { return .incorrect }
                                return .neutral
                            }
                            return isSelected ? .selected : .neutral
                        }()

                        QuizMultipleChoiceOptionRow(
                            letter: prefixLetter,
                            text: option,
                            state: state,
                            isInteractive: sessionState.canSubmitAnswer
                        ) {
                            guard sessionState.canSubmitAnswer else { return }
                            selectedMultipleChoiceOption = option
                        }
                    }
                }
            }
        }
        .task(id: item.id) {
            if sessionState == .answering {
                let speed = AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw)).rawValue
                let fb = audioService.speak(
                    text: audioText,
                    accent: accent,
                    kind: audioKind,
                    speechRateMultiplier: speed
                )
                listeningAudioErrorText = fb.succeeded ? nil : fb.errorMessage
            }
        }
    }

    private func switchListeningToNonAudioFallback(_ item: ContextualExerciseItem) {
        guard currentIndex < contextualQueue.count else { return }
        audioService.stop()
        audioService.stopRecordingSpeech()
        let poolMeanings = sessionPoolWords.map(\.vietnameseMeaning)
        let poolEnglish = sessionPoolWords.map(\.word)
        let converted = QuizEngine.fallbackNonAudioExercise(
            for: item,
            word: wordObject(for: item.wordID),
            poolMeanings: poolMeanings,
            poolEnglishTerms: poolEnglish,
            seed: sessionSeed &+ UInt64(currentIndex)
        )
        contextualQueue[currentIndex] = converted
        selectedMultipleChoiceOption = nil
        writingInput = ""
        listeningAudioErrorText = nil
        currentPronunciationAssessment = nil
        if converted.mode.isRecall {
            isWritingFieldFocused = true
        }
        persistSessionSnapshotIfNeeded()
    }

    private func contextualSpeakingView(for item: ContextualExerciseItem) -> some View {
        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
        let resolved = wordObject(for: item.wordID)?.resolvedIPA(for: accent)
        let displayIPA = resolved?.text ?? (item.ipa.isEmpty ? nil : item.ipa)

        return VStack(spacing: 14) {
            QuizQuestionPromptCard(
                promptText: item.vietnameseMeaning,
                mainDisplayText: item.targetWord,
                ipaText: displayIPA,
                partOfSpeech: item.partOfSpeech,
                showSpeakButton: false,
                illustrationWord: item.showVisualHint ? wordObject(for: item.wordID) : nil,
                onSpeak: {}
            )

            InteractivePronunciationCheckCardView(
                targetWord: item.targetWord,
                vietnameseMeaning: item.vietnameseMeaning,
                targetIPA: item.ipa,
                ipaUK: item.ipaUK,
                ipaUS: item.ipaUS,
                showHeaderTitle: false,
                audioService: audioService
            ) { evaluated in
                currentPronunciationAssessment = evaluated
            }

            if sessionState.canSubmitAnswer {
                Button {
                    switchListeningToNonAudioFallback(item)
                } label: {
                    Text("Đổi sang gõ từ")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                        .foregroundStyle(QuizPalette.secondaryInk)
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("speaking_fallback_typing_button")
            }
        }
    }

    private func contextualRecallView(for item: ContextualExerciseItem) -> some View {
        let feedbackState: QuizOptionVisualState = sessionState.isShowingFeedback
            ? (currentItemPassed ? .correct : .incorrect)
            : .neutral

        return VStack(spacing: 16) {
            QuizQuestionPromptCard(
                promptText: item.promptTitle,
                mainDisplayText: item.questionDisplay,
                ipaText: nil,
                partOfSpeech: (sessionState.isShowingFeedback || currentUsedHint != .none) ? item.partOfSpeech : "",
                showSpeakButton: false,
                illustrationWord: item.showVisualHint ? wordObject(for: item.wordID) : nil,
                hideTargetAndIPAForAccessibility: !sessionState.isShowingFeedback && item.mode.hidesTargetAndIPABeforeSubmit,
                onSpeak: {}
            )
            .id(item.id)

            if let cloze = item.clozeSentence, !cloze.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(cloze)
                        .font(AppTypography.exampleSentence)
                        .foregroundStyle(QuizPalette.primaryInk)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if showClozeTranslationHint,
                       let sentenceTrans = item.completedSentenceTranslation?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !sentenceTrans.isEmpty {
                        Text(sentenceTrans)
                            .font(AppTypography.exampleTranslation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .lineSpacing(AppTypography.readingLineSpacing)
                    }
                }
                .padding(16)
                .background(QuizPalette.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(QuizPalette.cardBorder, lineWidth: 1)
                )
            }

            QuizWritingInputBox(
                text: $writingInput,
                focusBinding: $isWritingFieldFocused,
                isEditable: sessionState.canSubmitAnswer,
                feedbackState: feedbackState,
                accessibilityID: "three_stage_writing_textfield"
            ) {
                if canCheckCurrentStep {
                    submitContextualItem(item)
                }
            }

            if sessionState.canSubmitAnswer {
                HStack(spacing: 10) {
                    if !item.maskedHint.isEmpty {
                        if currentUsedHint == .none {
                            Button {
                                currentUsedHint = .masked
                            } label: {
                                HStack(spacing: 5) {
                                    ScrollingoInlineIcon("sparkles", size: 13, color: QuizPalette.accentIndigo)
                                    Text("Gợi ý chữ cái")
                                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                                        .foregroundStyle(QuizPalette.accentIndigo)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(QuizPalette.cardSurface)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(QuizPalette.cardBorder, lineWidth: 1))
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("contextual_hint_button")
                        } else {
                            Text("Gợi ý: \(item.maskedHint)")
                                .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .callout))
                                .foregroundStyle(QuizPalette.accentIndigo)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(QuizPalette.mutedSurface)
                                .clipShape(Capsule())
                        }
                    }

                    if item.mode == .recallCloze,
                       !showClozeTranslationHint,
                       let sentenceTrans = item.completedSentenceTranslation?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !sentenceTrans.isEmpty {
                        Button {
                            showClozeTranslationHint = true
                            if currentUsedHint < .context {
                                currentUsedHint = .context
                            }
                        } label: {
                            HStack(spacing: 5) {
                                ScrollingoInlineIcon("text.bubble", size: 13, color: QuizPalette.secondaryInk)
                                Text("Dịch nghĩa câu")
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                                    .foregroundStyle(QuizPalette.secondaryInk)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(QuizPalette.cardSurface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(QuizPalette.cardBorder, lineWidth: 1))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("contextual_translation_hint_button")
                    }
                }
            }
        }
    }

    // MARK: - Empty Review State ("Bạn chưa có từ để ôn")

    private var emptyReviewStateView: some View {
        VStack(spacing: 20) {
            ScrollingoMascotView(width: 72)

            Text("Bạn chưa có từ để ôn")
                .font(AppTypography.screenTitle)
                .foregroundStyle(QuizPalette.primaryInk)
                .multilineTextAlignment(.center)

            Text("Học vài từ mới đầu tiên để mở kho ôn tập nhé!")
                .font(AppTypography.errorOrEmptyState)
                .foregroundStyle(QuizPalette.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            QuizPrimaryActionButton(title: "Bắt đầu học từ mới", isEnabled: true) {
                if let onRequestFirstNewWordLesson {
                    onRequestFirstNewWordLesson()
                } else {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: nil)
                    }
                }
            }
            .accessibilityIdentifier("empty_review_start_learning_button")

            Button("Đóng") {
                dismiss()
            }
            .font(AppTypography.secondaryButton)
            .foregroundStyle(QuizPalette.secondaryInk)
            .buttonStyle(.borderless)
        }
        .padding(Theme.Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Initialization & Session Resume

    private func initializeSessionIfNeeded() {
        guard contextualQueue.isEmpty && !isEmptyReviewState else { return }

        if let resumeSnapshot {
            let resolvedWords = QuizEngine.fetchWordsByIDs(resumeSnapshot.orderedWordIDs, context: modelContext)
            if !resolvedWords.isEmpty && !resumeSnapshot.queue.isEmpty {
                sessionID = resumeSnapshot.sessionID
                orderedSessionWords = resolvedWords
                var restoredLevels = Dictionary(
                    resolvedWords.map { ($0.id, $0.memoryLevel) },
                    uniquingKeysWith: { first, _ in first }
                )
                for (idStr, rawLevel) in resumeSnapshot.initialMemoryLevelsRaw {
                    if let uid = UUID(uuidString: idStr),
                       let level = WordMemoryLevel(rawValue: rawLevel) {
                        restoredLevels[uid] = level
                    }
                }
                initialMemoryLevels = restoredLevels
                sessionPoolWords = resolvedWords + QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 30)
                familiarizationWords = QuizEngine.fetchWordsByIDs(resumeSnapshot.familiarizationWordIDs, context: modelContext)
                familiarizationIndex = min(resumeSnapshot.familiarizationIndex, max(0, familiarizationWords.count - 1))
                isInFamiliarizationPhase = resumeSnapshot.isInFamiliarizationPhase && familiarizationIndex < familiarizationWords.count
                resumeFamiliarizationAfterQuickCheck = resumeSnapshot.resumeFamiliarizationAfterQuickCheck
                checkpointStartQueueIndex = resumeSnapshot.checkpointStartQueueIndex
                hasShownCheckpointGateInWave = resumeSnapshot.hasShownCheckpointGateInWave
                contextualQueue = resumeSnapshot.queue
                initialQueueCount = max(1, resumeSnapshot.initialQueueCount)
                submittedItemIDs = Set(resumeSnapshot.submittedItemIDs)
                completedItemIDs = submittedItemIDs
                var restoredIndex = min(resumeSnapshot.currentIndex, max(0, resumeSnapshot.queue.count - 1))
                while restoredIndex < resumeSnapshot.queue.count && submittedItemIDs.contains(resumeSnapshot.queue[restoredIndex].id) {
                    restoredIndex += 1
                }
                if restoredIndex >= resumeSnapshot.queue.count {
                    ActiveLearningSessionStore.clear()
                    sessionState = .completed
                    return
                }
                currentIndex = restoredIndex
                sessionNewWordIDs = Set(resumeSnapshot.newWordIDs)
                sessionDueReviewWordIDs = Set(resumeSnapshot.dueReviewWordIDs)
                familiarizedWordIDs = Set(resumeSnapshot.familiarizedWordIDs)
                independentRecalledWordIDs = Set(resumeSnapshot.independentRecalledWordIDs)
                learnedNewWordIDs = Set(resumeSnapshot.learnedNewWordIDs)
                reviewedDueWordIDs = Set(resumeSnapshot.reviewedDueWordIDs)
                extraReviewWordIDs = Set(resumeSnapshot.extraReviewWordIDs)
                var fails: [UUID: Int] = [:]
                for (k, v) in resumeSnapshot.wordSessionFailCounts {
                    if let uid = UUID(uuidString: k) {
                        fails[uid] = v
                    }
                }
                wordSessionFailCounts = fails
                if !isInFamiliarizationPhase,
                   let cpIdx = checkpointStartQueueIndex,
                   currentIndex >= cpIdx,
                   !hasShownCheckpointGateInWave,
                   !isAutomatedTestRun {
                    showCheckpointIntroGate = true
                }
                sessionState = .answering
                return
            }
            ActiveLearningSessionStore.clear()
        }

        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
        let hasAudioVoice = AudioService.resolveVoice(for: accent) != nil

        if mode == .combined {
            var newWordsForSession = targetWords
            var dueWordsForSession = initialDueReviewWords
            if newWordsForSession.isEmpty && dueWordsForSession.isEmpty {
                let picked = QuizEngine.fetchWordsForCombinedSession(
                    context: modelContext,
                    preferredCEFRLevel: preferredCEFRLevel,
                    maxNewCount: SessionPlanner.configuredCombinedNewWordsCount(),
                    maxDueReviewCount: SessionPlanner.defaultCombinedDueReviewCount,
                    includeSupplementaryLearnedIfNeeded: false
                )
                newWordsForSession = picked.newWords
                dueWordsForSession = picked.dueReviewWords
            }

            if newWordsForSession.isEmpty && dueWordsForSession.isEmpty {
                sessionState = .error("Hãy bật ít nhất một bộ từ trong Trang chủ hoặc thêm từ mới để bắt đầu.")
                return
            }

            // GỘP TRỰC TIẾP CẢ TỪ MỚI + TỪ CŨ VÀO CÙNG MỘT BUỔI HỌC:
            // Xem thẻ các từ mới -> "Đến giờ kiểm tra" -> Trộn xen kẽ câu hỏi của cả từ cũ đã học lẫn từ mới vừa học -> Tổng kết chung!
            configureUnifiedCombinedWave(
                newWords: newWordsForSession,
                oldWords: dueWordsForSession,
                hasAudioVoice: hasAudioVoice
            )
            return
        }

        let sourceWords: [VocabularyWord]
        if mode == .review || mode == .listeningPractice {
            let learnedInput = targetWords.filter { $0.memoryLevel != .newWord }
            if !learnedInput.isEmpty {
                sourceWords = learnedInput
            } else {
                sourceWords = QuizEngine.fetchWordsForReviewSession(context: modelContext, count: 6).words
            }
            if sourceWords.isEmpty {
                isEmptyReviewState = true
                return
            }
        } else {
            if !targetWords.isEmpty {
                sourceWords = targetWords.count > 10
                    ? QuizEngine.selectWordsForCollectionSession(collectionWords: targetWords, maxSessionSize: QuizEngine.configuredNewWordsPerSessionLimit())
                    : targetWords
            } else {
                sourceWords = QuizEngine.fetchWordsForNewLearningSession(context: modelContext).words
            }
            guard !sourceWords.isEmpty else {
                sessionState = .error("Hãy bật ít nhất một bộ từ trong Trang chủ hoặc thêm từ mới để bắt đầu.")
                return
            }
        }

        var seenSourceIDs = Set<UUID>()
        let uniqueSourceWords = sourceWords.filter { seenSourceIDs.insert($0.id).inserted }
        orderedSessionWords = uniqueSourceWords
        initialMemoryLevels = Dictionary(
            uniqueSourceWords.map { ($0.id, $0.memoryLevel) },
            uniquingKeysWith: { first, _ in first }
        )
        wordQuestionStats = [:]
        consecutiveCorrectStreak = 0
        hasShownCheckpointGateInWave = false
        sessionNewWordIDs = (mode == .newWords) ? Set(sourceWords.map(\.id)) : []
        sessionDueReviewWordIDs = (mode == .review) ? Set(sourceWords.map(\.id)) : []
        let distractors = QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 50)
        var mergedIDs = Set<UUID>()
        var pool: [VocabularyWord] = []
        for word in sourceWords + distractors where mergedIDs.insert(word.id).inserted {
            pool.append(word)
        }
        sessionPoolWords = pool

        if mode == .newWords {
            let unseenNewWords = sourceWords.filter { $0.needsFamiliarization }
            familiarizationWords = unseenNewWords
            familiarizationIndex = 0
            isInFamiliarizationPhase = !unseenNewWords.isEmpty
            showCheckpointIntroGate = unseenNewWords.isEmpty && !isAutomatedTestRun
            familiarizedWordIDs = Set(sourceWords.filter { !$0.needsFamiliarization }.map(\.id))

            let built = QuizEngine.buildContextualLearningQueue(
                for: sourceWords,
                allPoolWords: pool,
                includeSpeaking: false,
                seed: sessionSeed
            )
            contextualQueue = built
            initialQueueCount = built.count
            currentIndex = 0
            sessionState = built.isEmpty ? .error("Không tạo được bài học từ dữ liệu hiện tại.") : .answering
            persistSessionSnapshotIfNeeded()
        } else if mode == .listeningPractice {
            isInFamiliarizationPhase = false
            showCheckpointIntroGate = false
            let built = QuizEngine.buildListeningPracticeQueue(
                for: sourceWords,
                allPoolWords: pool,
                seed: sessionSeed
            )
            contextualQueue = built
            initialQueueCount = built.count
            currentIndex = 0
            sessionState = built.isEmpty ? .error("Không tạo được bài luyện nghe.") : .answering
        } else {
            isInFamiliarizationPhase = false
            showCheckpointIntroGate = !isAutomatedTestRun
            let built = QuizEngine.buildReviewOrShieldQuizQueue(
                for: sourceWords,
                allPoolWords: pool,
                preferSilentShortMode: false,
                includeSpeaking: false,
                seed: sessionSeed
            )
            contextualQueue = built
            initialQueueCount = built.count
            currentIndex = 0
            sessionState = built.isEmpty ? .error("Không tạo được bài ôn tập.") : .answering
        }
    }

    /// Cấu hình một lượt học KẾT HỢP NHỊP NHÀNG (Micro-Interleaved):
    /// 1) Giới thiệu từ mới A -> khóa nhớ ngay bằng 1 câu Nhận diện/Nghe -> xen 1 câu Ôn tập từ cũ (chỉ hỏi 1 lần!)
    /// 2) Chuyển chặng "Đến giờ kiểm tra" -> Chặng Tự nhớ cuối buổi cho các từ mới vừa học -> Tổng kết lên hạng!
    private func configureUnifiedCombinedWave(
        newWords: [VocabularyWord],
        oldWords: [VocabularyWord],
        hasAudioVoice: Bool
    ) {
        var seenNew = Set<UUID>()
        let uniqueNew = newWords.filter { seenNew.insert($0.id).inserted }
        var seenOld = Set(uniqueNew.map(\.id))
        let uniqueOld = oldWords.filter { seenOld.insert($0.id).inserted }
        let allSessionWords = uniqueNew + uniqueOld

        orderedSessionWords = allSessionWords
        initialMemoryLevels = Dictionary(uniqueKeysWithValues: allSessionWords.map { ($0.id, $0.memoryLevel) })
        wordQuestionStats = [:]
        submittedItemIDs = []
        completedItemIDs = []
        wordSessionFailCounts = [:]
        consecutiveCorrectStreak = 0
        totalCorrectSteps = 0
        answeredQuestionsCount = 0
        sessionNewWordIDs = Set(uniqueNew.map(\.id))
        sessionDueReviewWordIDs = Set(uniqueOld.map(\.id))
        learnedNewWordIDs = []
        reviewedDueWordIDs = []
        extraReviewWordIDs = []
        independentRecalledWordIDs = []

        let distractors = QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 50)
        var mergedIDs = Set<UUID>()
        var pool: [VocabularyWord] = []
        for word in allSessionWords + distractors where mergedIDs.insert(word.id).inserted {
            pool.append(word)
        }
        sessionPoolWords = pool

        // Luôn đi thẳng vào luồng xen kẽ ngay (không nhồi 3 màn từ điển liên tiếp trước khi được tương tác)
        familiarizationWords = []
        familiarizationIndex = 0
        isInFamiliarizationPhase = false
        hasShownCheckpointGateInWave = false
        checkpointStartQueueIndex = nil
        showCheckpointIntroGate = false
        familiarizedWordIDs = Set(uniqueNew.filter { !$0.needsFamiliarization }.map(\.id))

        let waveSeed = UInt64.random(in: 1...999_999)
        let planned = SessionPlanner.buildCombinedSessionQueue(
            newWords: uniqueNew,
            dueReviewWords: uniqueOld,
            allPoolWords: pool,
            hasAudio: hasAudioVoice,
            includeSpeaking: false,
            seed: waveSeed
        )

        checkpointStartQueueIndex = planned.checkpointStartIndex
        sessionContextHistory = planned.contextHistory
        currentItemShownAt = Date()
        showClozeTranslationHint = false
        lastEvaluationOutcome = nil
        let finalQueue = planned.queue

        contextualQueue = finalQueue
        initialQueueCount = finalQueue.count
        currentIndex = 0
        if finalQueue.isEmpty {
            sessionState = .error("Không tạo được bài học kết hợp.")
        } else {
            sessionState = .answering
            if uniqueNew.isEmpty && !isAutomatedTestRun {
                showCheckpointIntroGate = true
            }
            #if DEBUG
            if CommandLine.arguments.contains("-test_quiz_finish") {
                sessionState = .completed
            }
            #endif
        }
        persistSessionSnapshotIfNeeded()
    }

    private func launchNextContinuousWave() {
        sessionID = UUID()
        sessionStartedAt = Date()
        sessionCompletedAt = nil
        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
        let hasAudioVoice = AudioService.resolveVoice(for: accent) != nil

        let stats = VocabularyStatisticsService.shared.snapshot
        let allowedNew = DailyGoalAndStreakService.effectiveNewWordsCountForSession(
            requestedPerSession: SessionPlanner.configuredCombinedNewWordsCount(),
            learnedNewToday: stats.todayNewWordsLearnedCount,
            dailyLimit: stats.dailyNewWordsLimit
        )
        let nextPick = QuizEngine.fetchWordsForCombinedSession(
            context: modelContext,
            preferredCEFRLevel: preferredCEFRLevel,
            maxNewCount: max(1, allowedNew),
            maxDueReviewCount: SessionPlanner.defaultCombinedDueReviewCount,
            includeSupplementaryLearnedIfNeeded: false
        )
        if !nextPick.newWords.isEmpty || !nextPick.dueReviewWords.isEmpty {
            configureUnifiedCombinedWave(
                newWords: nextPick.newWords,
                oldWords: nextPick.dueReviewWords,
                hasAudioVoice: hasAudioVoice
            )
        } else {
            let duePick = QuizEngine.fetchWordsForReviewSession(
                context: modelContext,
                count: 4
            )
            let fallbackDue = Array(duePick.words.prefix(duePick.dueCount))
            if !fallbackDue.isEmpty {
                configureUnifiedCombinedWave(newWords: [], oldWords: fallbackDue, hasAudioVoice: hasAudioVoice)
            } else {
                dismiss()
            }
        }
    }

    private func persistSessionSnapshotIfNeeded() {
        guard (mode == .newWords || mode == .combined), !orderedSessionWords.isEmpty, sessionState != .completed else { return }
        var failDict: [String: Int] = [:]
        for (id, count) in wordSessionFailCounts {
            failDict[id.uuidString] = count
        }
        var levelsRaw: [String: String] = [:]
        for (id, level) in initialMemoryLevels {
            levelsRaw[id.uuidString] = level.rawValue
        }
        let snapshot = ActiveLearningSessionSnapshot(
            sessionID: sessionID,
            title: sessionTitle,
            modeRaw: mode.rawValue,
            scopeCollectionID: scopeCollectionID,
            orderedWordIDs: orderedSessionWords.map(\.id),
            newWordIDs: Array(sessionNewWordIDs),
            dueReviewWordIDs: Array(sessionDueReviewWordIDs),
            familiarizationWordIDs: familiarizationWords.map(\.id),
            familiarizationIndex: familiarizationIndex,
            isInFamiliarizationPhase: isInFamiliarizationPhase,
            queue: contextualQueue,
            initialQueueCount: initialQueueCount,
            currentIndex: currentIndex,
            wordSessionFailCounts: failDict,
            familiarizedWordIDs: Array(familiarizedWordIDs),
            independentRecalledWordIDs: Array(independentRecalledWordIDs),
            learnedNewWordIDs: Array(learnedNewWordIDs),
            reviewedDueWordIDs: Array(reviewedDueWordIDs),
            extraReviewWordIDs: Array(extraReviewWordIDs),
            submittedItemIDs: Array(submittedItemIDs),
            preferredCEFRRaw: preferredCEFRLevel?.code,
            initialMemoryLevelsRaw: levelsRaw,
            resumeFamiliarizationAfterQuickCheck: resumeFamiliarizationAfterQuickCheck,
            checkpointStartQueueIndex: checkpointStartQueueIndex,
            hasShownCheckpointGateInWave: hasShownCheckpointGateInWave,
            savedAt: Date()
        )
        ActiveLearningSessionStore.save(snapshot)
    }

    private func advanceInterleavedFamiliarization(item: ContextualExerciseItem, word: VocabularyWord) {
        word.markFamiliarized(at: Date())
        familiarizedWordIDs.insert(word.id)
        submittedItemIDs.insert(item.id)
        completedItemIDs.insert(item.id)
        try? modelContext.save()

        if currentIndex + 1 < contextualQueue.count {
            currentIndex += 1
            sessionState = .answering
            if let cpIdx = checkpointStartQueueIndex,
               currentIndex >= cpIdx,
               !hasShownCheckpointGateInWave,
               !isAutomatedTestRun {
                showCheckpointIntroGate = true
            } else if contextualQueue[currentIndex].mode.isRecall {
                isWritingFieldFocused = true
            }
            persistSessionSnapshotIfNeeded()
        } else {
            sessionCompletedAt = Date()
            ActiveLearningSessionStore.clear()
            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            sessionState = .completed
        }
    }

    private func handleInterleavedAlreadyKnow(item: ContextualExerciseItem, word: VocabularyWord) {
        _ = srsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .familiarization,
            result: .selfReportedKnown,
            userResponse: "ALREADY_KNOWN",
            sessionType: "dailyLearning",
            sessionID: sessionID
        )
        familiarizedWordIDs.insert(word.id)
        submittedItemIDs.insert(item.id)
        completedItemIDs.insert(item.id)
        try? modelContext.save()

        let beforeCount = contextualQueue.count
        let preservedPrefix = Array(contextualQueue.prefix(currentIndex + 1))
        let remainingSuffix = contextualQueue.dropFirst(currentIndex + 1).filter {
            !($0.wordID == word.id && !$0.isDueReviewItem)
        }
        let quickItem = QuizEngine.makeRecallItem(for: word, quickCheck: true)
        contextualQueue = preservedPrefix + [quickItem] + remainingSuffix
        if let cpIdx = checkpointStartQueueIndex {
            let delta = contextualQueue.count - beforeCount
            checkpointStartQueueIndex = max(currentIndex + 2, cpIdx + delta)
        }

        if currentIndex + 1 < contextualQueue.count {
            currentIndex += 1
            currentUsedHint = .none
            writingInput = ""
            selectedMultipleChoiceOption = nil
            sessionState = .answering
            isWritingFieldFocused = true
            persistSessionSnapshotIfNeeded()
        }
    }

    private func advanceFamiliarization(for word: VocabularyWord) {
        word.markFamiliarized(at: Date())
        familiarizedWordIDs.insert(word.id)
        try? modelContext.save()

        if familiarizationIndex + 1 < familiarizationWords.count {
            familiarizationIndex += 1
        } else {
            isInFamiliarizationPhase = false
            if !hasShownCheckpointGateInWave && !isAutomatedTestRun {
                showCheckpointIntroGate = true
            }
            sessionState = .answering
            if !showCheckpointIntroGate && currentContextualItem?.mode.isRecall == true {
                isWritingFieldFocused = true
            }
        }
        persistSessionSnapshotIfNeeded()
    }

    private func handleAlreadyKnow(for word: VocabularyWord) {
        // Bấm "Tôi biết từ này rồi" chỉ ghi nhận thao tác, chưa nâng trạng thái -> mở câu tự nhớ nhanh ngay
        _ = srsEngine.applyLearningAttempt(
            to: word,
            exerciseKind: .familiarization,
            result: .selfReportedKnown,
            userResponse: "ALREADY_KNOWN",
            sessionType: "dailyLearning",
            sessionID: sessionID
        )
        familiarizedWordIDs.insert(word.id)
        try? modelContext.save()

        // Bỏ câu nhận diện + recall cũ của từ này trong phần queue sắp tới, thay bằng 1 câu quickRecall ngay tại `currentIndex`
        let preservedPrefix = Array(contextualQueue.prefix(currentIndex))
        let remainingSuffix = contextualQueue.dropFirst(currentIndex).filter { $0.wordID != word.id }
        let quickItem = QuizEngine.makeRecallItem(for: word, quickCheck: true)
        contextualQueue = preservedPrefix + [quickItem] + remainingSuffix

        if familiarizationIndex + 1 < familiarizationWords.count {
            familiarizationIndex += 1
            resumeFamiliarizationAfterQuickCheck = true
        } else {
            resumeFamiliarizationAfterQuickCheck = false
        }
        isInFamiliarizationPhase = false
        currentUsedHint = .none
        writingInput = ""
        selectedMultipleChoiceOption = nil
        sessionState = .answering
        isWritingFieldFocused = true
        persistSessionSnapshotIfNeeded()
    }

    private func wordObject(for wordID: UUID) -> VocabularyWord? {
        orderedSessionWords.first(where: { $0.id == wordID })
            ?? targetWords.first(where: { $0.id == wordID })
            ?? sessionPoolWords.first(where: { $0.id == wordID })
    }

    // MARK: - Submission & Progress Tracking

    private func submitContextualItem(_ item: ContextualExerciseItem) {
        guard sessionState.canSubmitAnswer else { return }
        guard !submittedItemIDs.contains(item.id) else {
            sessionState = currentItemPassed ? .correct : .incorrect
            return
        }
        sessionState = .checking
        isWritingFieldFocused = false

        let elapsedSeconds = max(1, Int(Date().timeIntervalSince(currentItemShownAt).rounded()))
        let userResponseText: String
        let eval: ReviewResultType
        var evaluationOutcome: AnswerEvaluationOutcome? = nil

        if item.mode.isSpeaking {
            audioService.stopRecordingSpeech()
            guard let assessment = currentPronunciationAssessment else {
                sessionState = .answering
                return
            }
            userResponseText = "\(assessment.recognizedTranscript) (\(assessment.accuracyPercent)%)"
            if assessment.passed {
                eval = item.isRetryAfterReveal ? .correctAfterReveal : .correctFirstTry
            } else {
                eval = .incorrect
            }
        } else if item.mode.isRecall {
            let trimmed = writingInput.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                sessionState = .answering
                return
            }
            userResponseText = trimmed
            let wordObj = wordObject(for: item.wordID)
            let knownInflections = wordObj.map { EnglishWordFormEngine.forms(for: $0).map(\.formText) } ?? []
            let outcome = AnswerEvaluator.evaluateContextualRecallDetailed(
                userAnswer: trimmed,
                expectedAnswer: item.expectedAnswer,
                targetWord: item.targetWord,
                acceptedAnswers: item.acceptedAnswers,
                knownInflections: knownInflections,
                hintLevel: currentUsedHint,
                isAfterReveal: item.isRetryAfterReveal
            )
            evaluationOutcome = outcome
            eval = outcome.resultType
        } else {
            guard let selected = selectedMultipleChoiceOption else {
                sessionState = .answering
                return
            }
            userResponseText = selected
            let ok: Bool
            if item.mode.expectsEnglishChoice {
                ok = QuizEngine.normalizeContextualAnswer(selected) == QuizEngine.normalizeContextualAnswer(item.expectedAnswer)
            } else {
                ok = QuizEngine.evaluateMultipleChoice(selectedOption: selected, correctMeaning: item.expectedAnswer)
            }
            if ok {
                eval = item.isRetryAfterReveal ? .correctAfterReveal : (currentUsedHint != .none ? .correctWithHint : .correctFirstTry)
            } else {
                eval = .incorrect
            }
        }
        lastEvaluationOutcome = evaluationOutcome

        submittedItemIDs.insert(item.id)
        currentItemResult = eval
        let isPositive = eval.isSuccess
        currentItemPassed = isPositive
        answeredQuestionsCount += 1
        completedItemIDs.insert(item.id)

        var statEntry = wordQuestionStats[item.wordID] ?? (correct: 0, total: 0)
        statEntry.total += 1
        if isPositive {
            statEntry.correct += 1
            consecutiveCorrectStreak += 1
            totalCorrectSteps += 1
            if item.mode.isRecall && eval == .correctFirstTry {
                independentRecalledWordIDs.insert(item.wordID)
                extraReviewWordIDs.remove(item.wordID)
            } else if eval == .correctWithHint || eval == .correctAfterReveal {
                extraReviewWordIDs.insert(item.wordID)
            }
            audioService.playSoundEffect(.correct)
            if hapticFeedbackEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } else {
            consecutiveCorrectStreak = 0
            extraReviewWordIDs.insert(item.wordID)
            audioService.playSoundEffect(.incorrect)
            if hapticFeedbackEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }
        wordQuestionStats[item.wordID] = statEntry

        let priorFails = wordSessionFailCounts[item.wordID] ?? 0
        if !isPositive {
            wordSessionFailCounts[item.wordID] = priorFails + 1
        }

        var flaggedExtra = false
        if let wordObj = wordObject(for: item.wordID) {
            let eventKey = "\(sessionID.uuidString.lowercased()):\(item.id.uuidString.lowercased()):\(item.attemptNumber)"
            let outcome = srsEngine.applyLearningAttempt(
                to: wordObj,
                exerciseKind: item.mode.exerciseKind,
                result: eval,
                hintLevel: currentUsedHint.rawValue,
                timeTakenSeconds: Double(elapsedSeconds),
                userResponse: userResponseText,
                attemptNumber: item.attemptNumber,
                sessionType: (item.isDueReviewItem || mode == .review) ? "reviewSession" : "dailyLearning",
                sessionFailCountForWord: priorFails,
                sessionID: sessionID,
                eventKey: eventKey,
                senseID: wordObj.effectiveSenseKey,
                exampleID: item.exampleID,
                contextFingerprint: item.contextFingerprint,
                errorType: evaluationOutcome?.errorType ?? .none,
                pronunciationAccuracy: item.mode.isSpeaking ? currentPronunciationAssessment?.accuracyPercent : nil
            )
            flaggedExtra = outcome.isFlaggedForExtraReview
            if item.isDueReviewItem || sessionDueReviewWordIDs.contains(item.wordID) {
                reviewedDueWordIDs.insert(item.wordID)
            }
            if sessionNewWordIDs.contains(item.wordID) && wordObj.memoryLevel != .newWord {
                learnedNewWordIDs.insert(item.wordID)
            }
            try? modelContext.save()
        } else {
            flaggedExtra = !isPositive
        }

        // Sai khi còn >= 2 câu phía sau -> chèn lại sau vài câu (tối đa 1 lần) bằng ngữ cảnh MỚI hoặc recallTyping (§10)
        let remainingAfter = contextualQueue.count - (currentIndex + 1)
        let hasRoomInTurn = remainingAfter >= 2
        if !isPositive && item.attemptNumber < 2 && hasRoomInTurn {
            let poolMeanings = sessionPoolWords.map(\.vietnameseMeaning)
            let poolEnglish = sessionPoolWords.map(\.word)
            let insertedAt = QuizEngine.reinsertContextualRetryItem(
                item,
                into: &contextualQueue,
                currentIndex: currentIndex,
                poolMeanings: poolMeanings,
                poolEnglishTerms: poolEnglish,
                contextHistory: sessionContextHistory,
                targetWordObject: wordObject(for: item.wordID)
            )
            if let insertedAt, let cpIdx = checkpointStartQueueIndex, insertedAt <= cpIdx {
                checkpointStartQueueIndex = cpIdx + 1
            }
        }

        currentItemNeedsExtraReview = flaggedExtra || (!isPositive && !hasRoomInTurn) || (eval == .correctAfterReveal) || (eval == .correctWithHint)
        sessionState = isPositive ? .correct : .incorrect
        persistSessionSnapshotIfNeeded()
    }

    private func advanceToNextStep() {
        audioService.stopRecordingSpeech()
        selectedMultipleChoiceOption = nil
        writingInput = ""
        listeningAudioErrorText = nil
        currentPronunciationAssessment = nil
        currentUsedHint = .none
        showClozeTranslationHint = false
        lastEvaluationOutcome = nil
        currentItemShownAt = Date()
        currentItemNeedsExtraReview = false

        if resumeFamiliarizationAfterQuickCheck {
            resumeFamiliarizationAfterQuickCheck = false
            if currentIndex + 1 < contextualQueue.count {
                currentIndex += 1
            }
            isInFamiliarizationPhase = true
            sessionState = .answering
            persistSessionSnapshotIfNeeded()
            return
        }

        if currentIndex + 1 < contextualQueue.count {
            currentIndex += 1
            sessionState = .answering
            if let cpIdx = checkpointStartQueueIndex,
               currentIndex >= cpIdx,
               !hasShownCheckpointGateInWave,
               !isAutomatedTestRun {
                showCheckpointIntroGate = true
            } else if contextualQueue[currentIndex].mode.isRecall {
                isWritingFieldFocused = true
            }
            persistSessionSnapshotIfNeeded()
        } else {
            sessionCompletedAt = Date()
            if mode == .newWords || mode == .combined {
                ActiveLearningSessionStore.clear()
            }
            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            audioService.playSoundEffect(.lessonComplete)
            sessionState = .completed
        }
    }

    // MARK: - Level Progression Summary View (Từ lên hạng · Chưa lên hạng · Qua bài kiểm tra · Từ xuống hạng + Cày tiếp thôi)

    private var sessionSummaryView: some View {
        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
        return SessionLevelProgressionSummaryView(
            words: orderedSessionWords,
            initialLevels: initialMemoryLevels,
            newWordIDs: sessionNewWordIDs,
            questionStats: wordQuestionStats,
            failCounts: wordSessionFailCounts,
            accent: accent,
            onGoHome: {
                ActiveLearningSessionStore.clear()
                dismiss()
            },
            onContinueGrinding: {
                ActiveLearningSessionStore.clear()
                if !hasShownStreakInSession && !isAutomatedTestRun {
                    hasShownStreakInSession = true
                    showStreakMilestoneInterlude = true
                } else {
                    launchNextContinuousWave()
                }
            }
        )
    }
}

// MARK: - Continuous Loop Subviews (Checkpoint Gate, Cloze Word Chips, Level Progression Summary & Streak Milestone)

private struct CheckpointIntroGateView: View {
    let newWordCount: Int
    let oldReviewWordCount: Int
    let questionCount: Int
    let onStart: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    ScrollingoInlineIcon("xmark", size: 16, color: QuizPalette.secondaryInk)
                        .frame(width: 36, height: 36)
                        .background(QuizPalette.cardSurface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 10)

            Spacer()

            VStack(spacing: 18) {
                ScrollingoMascotView(width: 112, mood: .curious, interactive: true)

                VStack(spacing: 6) {
                    Text("Đến giờ kiểm tra!")
                        .font(AppTypography.screenTitle)
                        .foregroundStyle(QuizPalette.primaryInk)

                    Text("Thử tự nhớ lại các từ vừa học nào.")
                        .font(AppTypography.usageExplanation)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 8) {
                    if newWordCount > 0 {
                        HStack(spacing: 5) {
                            ScrollingoInlineIcon("sparkles", size: 13, color: Color(hex: 0x7C3AED))
                            Text("\(newWordCount) từ mới")
                                .font(AppTypography.metadataLabel)
                                .foregroundStyle(Color(hex: 0x7C3AED))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0xF3E8FF))
                        .clipShape(Capsule())
                    }
                    if oldReviewWordCount > 0 {
                        HStack(spacing: 5) {
                            ScrollingoInlineIcon("arrow.triangle.2.circlepath", size: 13, color: Theme.Colors.prepBlue)
                            Text("\(oldReviewWordCount) từ ôn")
                                .font(AppTypography.metadataLabel)
                                .foregroundStyle(Theme.Colors.prepBlue)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.Colors.prepBlueTint)
                        .clipShape(Capsule())
                    }
                    if newWordCount == 0 && oldReviewWordCount == 0 {
                        Text("\(questionCount) câu hỏi")
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Theme.Colors.prepBlueTint)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 28)

            Spacer()

            Button {
                AudioService.shared.playUISound(.stepAdvance)
                onStart()
            } label: {
                Text("Bắt đầu kiểm tra")
                    .font(AppTypography.primaryButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.learningGreen,
                    depthColor: Theme.Colors.learningGreenDepth,
                    cornerRadius: 27,
                    depthHeight: 4
                )
            )
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.bottom, 18)
            .accessibilityIdentifier("checkpoint_intro_start_button")
        }
    }
}

private struct ClozeWordChipsExerciseView: View {
    let promptTitle: String
    let vietnameseSentenceHint: String
    let clozeSentence: String
    let options: [String]
    let selectedOption: String?
    let expectedAnswer: String
    let isShowingFeedback: Bool
    let isCorrectAnswer: Bool
    let isInteractive: Bool
    let onSelectOption: (String) -> Void

    private var sentenceParts: (prefix: String, suffix: String) {
        if let range = clozeSentence.range(of: "[ ______ ]") {
            return (String(clozeSentence[..<range.lowerBound]), String(clozeSentence[range.upperBound...]))
        }
        if let range = clozeSentence.range(of: "______") {
            return (String(clozeSentence[..<range.lowerBound]), String(clozeSentence[range.upperBound...]))
        }
        return (clozeSentence + " ", "")
    }

    private var slotTint: Color {
        if isShowingFeedback {
            return isCorrectAnswer ? Theme.Colors.learningGreenDepth : Theme.Colors.coralRed
        }
        return selectedOption == nil ? Theme.Colors.prepBlue : Theme.Colors.prepBlue
    }

    var body: some View {
        let parts = sentenceParts

        VStack(alignment: .leading, spacing: 20) {
            Text(promptTitle)
                .font(AppTypography.exerciseQuestionPrompt)
                .foregroundStyle(QuizPalette.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .center, spacing: 12) {
                ScrollingoMascotView(width: 48, mood: .curious, interactive: true)

                Text(vietnameseSentenceHint)
                    .font(AppTypography.exampleTranslation)
                    .foregroundStyle(QuizPalette.primaryInk)
                    .lineSpacing(AppTypography.readingLineSpacing)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(QuizPalette.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(QuizPalette.cardBorder, lineWidth: 1.2)
                    )
            }

            // Câu tiếng Anh có ô trống lấp trực tiếp bằng chip từ vừa chọn
            VStack(alignment: .leading, spacing: 8) {
                let filledWord = selectedOption ?? "          "
                (
                    Text(parts.prefix)
                        .font(AppTypography.exampleSentence)
                        .foregroundColor(QuizPalette.primaryInk)
                    + Text("  \(filledWord)  ")
                        .font(AppTypography.exampleTargetWordHighlight)
                        .foregroundColor(selectedOption == nil ? QuizPalette.secondaryInk : slotTint)
                        .underline(true, color: slotTint)
                    + Text(parts.suffix)
                        .font(AppTypography.exampleSentence)
                        .foregroundColor(QuizPalette.primaryInk)
                )
                .lineSpacing(AppTypography.readingLineSpacing)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuizPalette.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(QuizPalette.cardBorder, lineWidth: 1.2)
            )

            // Các chip từ bấm chọn để lấp vào chỗ trống
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 10)], spacing: 10) {
                ForEach(options, id: \.self) { option in
                    let isSelected = (selectedOption == option)
                    let isExpected = QuizEngine.normalizeContextualAnswer(option) == QuizEngine.normalizeContextualAnswer(expectedAnswer)

                    let bg: Color = {
                        if isShowingFeedback {
                            if isExpected { return Theme.Colors.learningGreenTint }
                            if isSelected && !isCorrectAnswer { return Theme.Colors.coralRedTint }
                            return QuizPalette.cardSurface
                        }
                        return isSelected ? Theme.Colors.prepBlueTint : QuizPalette.cardSurface
                    }()

                    let border: Color = {
                        if isShowingFeedback {
                            if isExpected { return Theme.Colors.learningGreen }
                            if isSelected && !isCorrectAnswer { return Theme.Colors.coralRed }
                            return QuizPalette.cardBorder
                        }
                        return isSelected ? Theme.Colors.prepBlue : QuizPalette.cardBorder
                    }()

                    Button {
                        AudioService.shared.playUISound(.uiSelect)
                        onSelectOption(option)
                    } label: {
                        Text(option)
                            .font(AppTypography.exerciseAnswerOption)
                            .foregroundStyle(isSelected ? Theme.Colors.prepBlue : QuizPalette.primaryInk)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(bg)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(border, lineWidth: isSelected || (isShowingFeedback && isExpected) ? 1.8 : 1.2)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!isInteractive)
                }
            }
        }
    }
}

private struct WordProgressionItem: Identifiable {
    let id: UUID
    let word: VocabularyWord
    let beforeLevel: WordMemoryLevel
    let afterLevel: WordMemoryLevel
    let correctCount: Int
    let totalCount: Int
}

private struct SessionLevelProgressionSummaryView: View {
    let words: [VocabularyWord]
    let initialLevels: [UUID: WordMemoryLevel]
    let newWordIDs: Set<UUID>
    let questionStats: [UUID: (correct: Int, total: Int)]
    let failCounts: [UUID: Int]
    let accent: PronunciationAccent
    let onGoHome: () -> Void
    let onContinueGrinding: () -> Void

    private func rank(_ level: WordMemoryLevel) -> Int {
        switch level {
        case .newWord: return 0
        case .familiar: return 1
        case .solid: return 2
        case .mastered: return 3
        }
    }

    private var classifiedItems: (
        promoted: [WordProgressionItem],
        unchanged: [WordProgressionItem],
        passedCheck: [WordProgressionItem],
        demoted: [WordProgressionItem]
    ) {
        var promoted: [WordProgressionItem] = []
        var unchanged: [WordProgressionItem] = []
        var passedCheck: [WordProgressionItem] = []
        var demoted: [WordProgressionItem] = []

        for word in words {
            let before = initialLevels[word.id] ?? word.memoryLevel
            let after = word.memoryLevel
            let st = questionStats[word.id] ?? (correct: 0, total: 0)
            let item = WordProgressionItem(
                id: word.id,
                word: word,
                beforeLevel: before,
                afterLevel: after,
                correctCount: st.correct,
                totalCount: st.total
            )
            let bRank = rank(before)
            let aRank = rank(after)

            if aRank > bRank {
                promoted.append(item)
            } else if aRank < bRank {
                demoted.append(item)
            } else if before == .newWord || newWordIDs.contains(word.id) || (failCounts[word.id] ?? 0) > 0 {
                unchanged.append(item)
            } else {
                passedCheck.append(item)
            }
        }
        return (promoted, unchanged, passedCheck, demoted)
    }

    var body: some View {
        let groups = classifiedItems

        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    ScrollingoMascotView(
                        width: 84,
                        mood: groups.demoted.isEmpty ? .proud : .encouraging,
                        interactive: true
                    )
                    .padding(.top, 14)

                    VStack(spacing: 6) {
                        Text(groups.promoted.isEmpty ? "Giữ phong độ rất chắc!" : "Tuyệt vời, lên hạng rồi!")
                            .font(AppTypography.screenTitle)
                            .foregroundStyle(QuizPalette.primaryInk)
                            .multilineTextAlignment(.center)

                        Text(summarySubtitle(groups: groups))
                            .font(AppTypography.usageExplanation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .multilineTextAlignment(.center)
                    }

                    let extraReviewCount = words.filter { $0.isFlaggedForExtraReview }.count
                    let exposedNewCount = words.filter { newWordIDs.contains($0.id) }.count
                    let trulyRememberedCount = words.filter { $0.memoryLevel != .newWord && (questionStats[$0.id]?.correct ?? 0) > 0 }.count
                    let statsSnap = VocabularyStatisticsService.shared.snapshot

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        statCard(title: "Từ mới đã tiếp xúc", value: "\(exposedNewCount)", icon: "sparkles", tint: Theme.Colors.prepBlue, bg: Theme.Colors.prepBlueTint)
                        statCard(title: "Thực sự ghi nhớ", value: "\(trulyRememberedCount)", icon: "checkmark.seal.fill", tint: Theme.Colors.learningGreenDepth, bg: Theme.Colors.learningGreenTint)
                        statCard(title: "Từ nâng bậc", value: "\(groups.promoted.count)", icon: "arrow.up.circle.fill", tint: Theme.Colors.streakOrangeDepth, bg: Theme.Colors.streakOrangeTint)
                        statCard(title: "Cần ôn thêm", value: "\(extraReviewCount)", icon: "arrow.triangle.2.circlepath", tint: extraReviewCount == 0 ? QuizPalette.secondaryInk : Theme.Colors.coralRed, bg: extraReviewCount == 0 ? QuizPalette.mutedSurface : Theme.Colors.coralRedTint)
                    }

                    HStack(spacing: 10) {
                        ScrollingoTargetIcon(isCompleted: statsSnap.todayNewWordsLearnedCount >= statsSnap.dailyNewWordsLimit, size: 18)
                        Text("Mục tiêu hôm nay: \(statsSnap.todayNewWordsLearnedCount)/\(statsSnap.dailyNewWordsLimit) từ mới")
                            .font(AppTypography.metadataLabel.monospacedDigit())
                            .foregroundStyle(QuizPalette.primaryInk)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(QuizPalette.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(QuizPalette.cardBorder, lineWidth: 1)
                    )

                    if !groups.promoted.isEmpty {
                        wordGroupSection(title: "Từ lên hạng (\(groups.promoted.count))", items: groups.promoted, kind: .promoted)
                    }
                    if !groups.unchanged.isEmpty {
                        wordGroupSection(title: "Từ chưa lên hạng (\(groups.unchanged.count))", items: groups.unchanged, kind: .unchanged)
                    }
                    if !groups.passedCheck.isEmpty {
                        wordGroupSection(title: "Từ qua bài kiểm tra (\(groups.passedCheck.count))", items: groups.passedCheck, kind: .passed)
                    }
                    if !groups.demoted.isEmpty {
                        wordGroupSection(title: "Từ xuống hạng (\(groups.demoted.count))", items: groups.demoted, kind: .demoted)
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button {
                    AudioService.shared.playUISound(.uiTap)
                    onGoHome()
                } label: {
                    Text("Về trang chủ")
                        .font(AppTypography.secondaryButton)
                        .foregroundStyle(QuizPalette.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: QuizPalette.cardSurface,
                        depthColor: Theme.Colors.tactileBorderBottom,
                        borderColor: QuizPalette.cardBorder,
                        cornerRadius: 25,
                        depthHeight: 3
                    )
                )
                .accessibilityIdentifier("quiz_finish_button")

                Button {
                    AudioService.shared.playUISound(.stepAdvance)
                    onContinueGrinding()
                } label: {
                    Text("Cày tiếp thôi")
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.learningGreen,
                        depthColor: Theme.Colors.learningGreenDepth,
                        cornerRadius: 25,
                        depthHeight: 3.5
                    )
                )
                .accessibilityIdentifier("session_continue_grinding_button")
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 10)
            .padding(.bottom, 14)
            .background(QuizPalette.canvasBackground.ignoresSafeArea(edges: .bottom))
        }
    }

    private enum GroupKind {
        case promoted, unchanged, passed, demoted
    }

    private func summarySubtitle(groups: (promoted: [WordProgressionItem], unchanged: [WordProgressionItem], passedCheck: [WordProgressionItem], demoted: [WordProgressionItem])) -> String {
        if !groups.promoted.isEmpty {
            let stayCount = groups.unchanged.count + groups.passedCheck.count
            return stayCount > 0
                ? "\(groups.promoted.count) từ vừa lên hạng nhờ bạn nhớ tốt hơn. \(stayCount) từ giữ hạng để củng cố thêm."
                : "Toàn bộ \(groups.promoted.count) từ trong chặng này đều đã lên hạng!"
        }
        if !groups.passedCheck.isEmpty {
            return "\(groups.passedCheck.count) từ đã vượt qua bài kiểm tra ôn tập."
        }
        return "Bấm Cày tiếp thôi để học tiếp từ mới và nâng hạng từ."
    }

    private func statCard(title: String, value: String, icon: String, tint: Color, bg: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(bg)
                        .frame(width: 30, height: 30)
                    ScrollingoVectorGlyph(
                        systemName: icon,
                        size: 15,
                        primaryColor: tint,
                        accentColor: tint.opacity(0.75)
                    )
                }

                Text(value)
                    .font(AppTypography.custom(.montserratSemiBold, size: 22, relativeTo: .title2, monospacedDigits: true))
                    .foregroundStyle(tint)
            }

            Text(title)
                .font(AppTypography.prominentMetricDescription)
                .foregroundStyle(QuizPalette.secondaryInk)
                .lineLimit(1)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QuizPalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(QuizPalette.cardBorder, lineWidth: 1.2)
        )
    }

    private func wordGroupSection(title: String, items: [WordProgressionItem], kind: GroupKind) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(AppTypography.sectionHeading)
                .foregroundStyle(QuizPalette.primaryInk)

            ForEach(items) { entry in
                let ipa = entry.word.displayFormattedIPA(for: accent, includeSlashes: true).text ?? ""
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(entry.word.word)
                            .font(AppTypography.listVocabularyWord)
                            .foregroundStyle(QuizPalette.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                    }

                    if !ipa.isEmpty {
                        Text(ipa)
                            .font(AppTypography.ipaText)
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Text(entry.word.vietnameseMeaning)
                        .font(AppTypography.relatedPhrase)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        switch kind {
                        case .promoted:
                            levelCapsule(level: entry.beforeLevel, tint: QuizPalette.secondaryInk, bg: QuizPalette.mutedSurface)
                            ScrollingoInlineIcon("arrow.right", size: 12, color: Theme.Colors.learningGreenDepth)
                            levelCapsule(level: entry.afterLevel, tint: Theme.Colors.learningGreenDepth, bg: Theme.Colors.learningGreenTint)
                        case .unchanged:
                            levelCapsule(level: entry.afterLevel, tint: Theme.Colors.streakOrangeDepth, bg: Theme.Colors.streakOrangeTint)
                            Text("Giữ bậc · Cần củng cố")
                                .font(AppTypography.metadataLabel)
                                .foregroundStyle(QuizPalette.secondaryInk)
                        case .passed:
                            levelCapsule(level: entry.afterLevel, tint: Theme.Colors.prepBlue, bg: Theme.Colors.prepBlueTint)
                            Text("Đã qua bài kiểm tra")
                                .font(AppTypography.metadataLabel)
                                .foregroundStyle(Theme.Colors.learningGreenDepth)
                        case .demoted:
                            levelCapsule(level: entry.beforeLevel, tint: QuizPalette.secondaryInk, bg: QuizPalette.mutedSurface)
                            ScrollingoInlineIcon("arrow.right", size: 12, color: Theme.Colors.coralRed)
                            levelCapsule(level: entry.afterLevel, tint: Theme.Colors.coralRed, bg: Theme.Colors.coralRedTint)
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuizPalette.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(QuizPalette.cardBorder, lineWidth: 1.2)
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func levelCapsule(level: WordMemoryLevel, tint: Color, bg: Color) -> some View {
        HStack(spacing: 5) {
            MemoryLevelBadgeView(level: level, size: 15)
            Text(level.fullVietnameseTitle)
                .font(AppTypography.metadataLabel)
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(bg)
        .clipShape(Capsule())
    }
}

private struct SessionStreakMilestoneView: View {
    let streakDays: Int
    let onContinue: () -> Void

    private let dayLabels = ["Th 2", "Th 3", "Th 4", "Th 5", "Th 6", "Th 7", "CN"]

    private var todayMondayBasedIndex: Int {
        let weekday = Calendar.current.component(.weekday, from: Date())
        // Sunday = 1 -> 6, Monday = 2 -> 0 ... Saturday = 7 -> 5
        return (weekday + 5) % 7
    }

    var body: some View {
        VStack(spacing: 22) {
            Spacer()

            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    ScrollingoMascotView(width: 66, mood: .proud, interactive: true)
                    ScrollingoFlameIcon(isFrozen: false, size: 46)
                }

                Text("\(streakDays)")
                    .font(AppTypography.custom(.montserratSemiBold, size: 54, relativeTo: .largeTitle, monospacedDigits: true))
                    .foregroundStyle(Theme.Colors.streakOrangeDepth)

                Text("Chuỗi ngày học")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(QuizPalette.primaryInk)
            }

            HStack(spacing: 10) {
                ForEach(0..<7, id: \.self) { idx in
                    let isActive = idx <= todayMondayBasedIndex && (todayMondayBasedIndex - idx) < streakDays
                    VStack(spacing: 6) {
                        Text(dayLabels[idx])
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2))
                            .foregroundStyle(idx == todayMondayBasedIndex ? Theme.Colors.streakOrangeDepth : QuizPalette.secondaryInk)
                        ZStack {
                            Circle()
                                .fill(isActive ? Theme.Colors.streakOrange : QuizPalette.mutedSurface)
                                .frame(width: 32, height: 32)
                            if isActive {
                                ScrollingoInlineIcon("checkmark", size: 14, color: .white)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(16)
            .background(QuizPalette.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(QuizPalette.cardBorder, lineWidth: 1.2)
            )
            .padding(.horizontal, Theme.Spacing.medium)

            Spacer()

            Button {
                AudioService.shared.playUISound(.mascotCheer)
                onContinue()
            } label: {
                Text("Bắt đầu nào")
                    .font(AppTypography.custom(.montserratSemiBold, size: 17.5, relativeTo: .headline))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.learningGreen,
                    depthColor: Theme.Colors.learningGreenDepth,
                    cornerRadius: 27,
                    depthHeight: 4
                )
            )
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.bottom, 18)
        }
    }
}

private struct SessionShortMotivatorView: View {
    var body: some View {
        VStack(spacing: 16) {
            ScrollingoMascotView(width: 96, mood: .cheering, interactive: true)
            Text("Đọc to giúp nhớ từ siêu lâu!")
                .font(AppTypography.custom(.montserratSemiBold, size: 18, relativeTo: .headline))
                .foregroundStyle(QuizPalette.primaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
