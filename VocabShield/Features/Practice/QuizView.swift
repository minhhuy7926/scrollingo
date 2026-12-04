import SwiftUI
import SwiftData
#if canImport(FamilyControls)
import FamilyControls
#endif
#if canImport(ManagedSettings)
import ManagedSettings
#endif

// MARK: - Shield Unlock Quiz View (Silent Short Mode Using Only Learned Words)

public struct QuizView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let initialWords: [VocabularyWord]
    private let customRewardSeconds: Int?
    private let pendingChallenge: PendingVocabularyChallenge?
    private let onStartFirstLesson: (() -> Void)?
    @Query private var rules: [AppLimitRule]
    @ObservedObject private var emergencyManager = EmergencyExitManager.shared

    private let srsEngine = SRSEngine()
    private let audioService = AudioService.shared
    private let unlockManager = UnlockSessionManager.shared
    private let coordinator = ScreenTimeMonitoringCoordinator.shared
    @State private var sessionID: UUID = UUID()

    @AppStorage("showIPADuringQuiz") private var showIPADuringQuiz: Bool = true
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue

    // Snapshot các câu hỏi cho phiên Quiz (chỉ từ đã học, không chứa New Word)
    @State private var loadedWords: [VocabularyWord] = []
    @State private var exerciseItems: [ContextualExerciseItem] = []
    @State private var initialQuestionCount: Int = 0
    @State private var currentIndex: Int = 0
    @State private var userAnswer: String = ""
    @State private var selectedMultipleChoiceOption: String? = nil
    @State private var currentUsedHint: HintLevel = .none
    @State private var currentAnswerResult: ReviewResultType? = nil
    @State private var currentNeedsExtraReview: Bool = false
    @State private var completedItemIDs: Set<UUID> = []
    @State private var submittedItemIDs: Set<UUID> = []
    @State private var sessionState: QuizSessionState = .loading
    @State private var hasNoEligibleReviewWords: Bool = false
    @State private var saveErrorMessage: String? = nil

    // Trạng thái mở khóa & Transaction Safety (§6.1 V12.0)
    @State private var hasExecutedUnlock: Bool = false
    @State private var isShieldVerifiedRemoved: Bool = false
    @State private var isRewardMonitoringActive: Bool = false
    @State private var unlockErrorText: String? = nil

    // Thống kê & thời gian học thực tế
    @State private var completedCorrectCount: Int = 0
    @State private var incorrectCount: Int = 0
    @State private var answeredCount: Int = 0
    @State private var sessionStartedAt: Date = Date()
    @State private var sessionCompletedAt: Date? = nil
    @State private var currentItemShownAt: Date = Date()
    @State private var showSentenceTranslationHint: Bool = false
    @State private var sessionContextHistory = SessionContextHistory()

    @FocusState private var isFieldFocused: Bool

    private var matchedRule: AppLimitRule? {
        if let challenge = pendingChallenge {
            if let byID = rules.first(where: { $0.id.uuidString.lowercased() == challenge.appLimitRuleID }) {
                return byID
            }
            if !challenge.tokenData.isEmpty,
               let byToken = rules.first(where: { $0.applicationTokenData == challenge.tokenData }) {
                return byToken
            }
        }
        return rules.first(where: { $0.isEnabled && $0.applicationToken != nil }) ?? rules.first(where: { $0.isEnabled })
    }

    private var effectiveRewardSeconds: Int {
        if let custom = customRewardSeconds {
            return custom
        }
        if let challenge = pendingChallenge {
            return challenge.rewardDurationSeconds
        }
        return matchedRule?.rewardDurationSeconds ?? 2400
    }

    private var targetAppName: String {
        if let challenge = pendingChallenge,
           !challenge.appDisplayName.isEmpty,
           challenge.appDisplayName != "Ứng dụng được bảo vệ",
           challenge.appDisplayName != "Ứng dụng đã chọn" {
            return challenge.appDisplayName
        }
        if let rule = matchedRule,
           !rule.appDisplayName.isEmpty,
           rule.appDisplayName != "Ứng dụng được bảo vệ",
           rule.appDisplayName != "Ứng dụng đã chọn" {
            return rule.appDisplayName
        }
        return "ứng dụng giải trí"
    }

    #if canImport(ManagedSettings)
    private var targetApplicationToken: ApplicationToken? {
        if let token = pendingChallenge?.applicationToken {
            return token
        }
        return matchedRule?.applicationToken
    }
    #endif

    public init(
        words: [VocabularyWord],
        customRewardSeconds: Int? = nil,
        challenge: PendingVocabularyChallenge? = nil,
        onStartFirstLesson: (() -> Void)? = nil
    ) {
        self.customRewardSeconds = customRewardSeconds
        self.pendingChallenge = challenge
        self.onStartFirstLesson = onStartFirstLesson

        // Quiz sau giải trí và Quiz ôn từ CHỈ dùng từ đã học (Familiar / Solid / Mastered)
        let learnedOnly = words.filter { $0.memoryLevel != .newWord }
        let countLimit = challenge?.requiredQuestionCount ?? learnedOnly.count
        let slicedWords = countLimit > 0 ? Array(learnedOnly.prefix(countLimit)) : learnedOnly
        self.initialWords = slicedWords
        let built = SessionPlanner.buildSmartScreenTimeQuizQueue(
            for: slicedWords,
            allPoolWords: learnedOnly,
            preferSilentShortMode: true,
            seed: 42
        )
        _exerciseItems = State(initialValue: built)
        _initialQuestionCount = State(initialValue: built.count)
        _sessionState = State(initialValue: built.isEmpty ? .loading : .answering)
    }

    private var currentItem: ContextualExerciseItem? {
        guard currentIndex < exerciseItems.count else { return nil }
        return exerciseItems[currentIndex]
    }

    private var progressRatio: Double {
        QuizSessionMetrics.progressRatio(
            completedUniqueCount: completedItemIDs.count,
            totalUniqueCount: max(1, initialQuestionCount)
        )
    }

    private var trimmedUserAnswer: String {
        userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isCheckButtonEnabled: Bool {
        guard sessionState.canSubmitAnswer, let item = currentItem else { return false }
        if item.mode.isRecall {
            return !trimmedUserAnswer.isEmpty
        }
        return selectedMultipleChoiceOption != nil
    }

    private var elapsedStudySeconds: Int {
        Int((sessionCompletedAt ?? Date()).timeIntervalSince(sessionStartedAt))
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                QuizPalette.canvasBackground.ignoresSafeArea()

                if hasNoEligibleReviewWords {
                    emptyNoReviewWordsView
                } else {
                    switch sessionState {
                    case .completed:
                        quizSummaryView

                    case .loading:
                        loadingView

                    case .error(let message):
                        errorStateView(message: message)

                    case .answering, .checking, .correct, .incorrect, .skipped:
                        if let item = currentItem {
                            VStack(spacing: 0) {
                                QuizHeaderAndProgressView(
                                    stageTitle: pendingChallenge != nil ? "Mở khóa \(targetAppName)" : "Ôn từ đã học",
                                    currentStep: currentIndex + 1,
                                    totalSteps: exerciseItems.count,
                                    progressRatio: progressRatio,
                                    emergencyTitle: (pendingChallenge != nil && emergencyManager.canActivateEmergency()) ? "Khẩn cấp" : nil,
                                    onEmergencyTap: (pendingChallenge != nil && emergencyManager.canActivateEmergency()) ? {
                                        emergencyManager.activateEmergency()
                                        coordinator.refreshPendingChallenges(rules: rules)
                                        coordinator.activeQuizChallenge = nil
                                        dismiss()
                                    } : nil,
                                    onClose: {
                                        coordinator.activeQuizChallenge = nil
                                        dismiss()
                                    }
                                )

                                ScrollView(showsIndicators: false) {
                                    VStack(spacing: Theme.Spacing.large) {
                                        let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
                                        let wordMatch = lookupWord(id: item.wordID)
                                        let pronDesc = wordMatch?.lexicalPronunciationDescriptor()
                                        let verifiedIPA = (accent == .us)
                                            ? (pronDesc?.isUSVerified == true ? pronDesc?.usIPA : nil)
                                            : (pronDesc?.isUKVerified == true ? pronDesc?.ukIPA : nil)

                                        QuizQuestionPromptCard(
                                            promptText: item.promptTitle,
                                            mainDisplayText: item.questionDisplay,
                                            ipaText: (showIPADuringQuiz && !item.mode.hidesTargetAndIPABeforeSubmit) ? verifiedIPA : nil,
                                            partOfSpeech: item.mode.hidesTargetAndIPABeforeSubmit ? "" : item.partOfSpeech,
                                            showSpeakButton: showIPADuringQuiz && !item.mode.hidesTargetAndIPABeforeSubmit,
                                            illustrationWord: nil,
                                            hideTargetAndIPAForAccessibility: item.mode.hidesTargetAndIPABeforeSubmit,
                                            onSpeak: {
                                                _ = audioService.speak(text: item.targetWord, accent: accent)
                                            }
                                        )
                                        .id(item.id)

                                        if item.mode.isRecall {
                                            if let cloze = item.clozeSentence, !cloze.isEmpty {
                                                VStack(alignment: .leading, spacing: 8) {
                                                    Text(cloze)
                                                        .font(AppTypography.exampleSentence)
                                                        .foregroundStyle(QuizPalette.primaryInk)
                                                        .lineSpacing(AppTypography.readingLineSpacing)
                                                        .frame(maxWidth: .infinity, alignment: .leading)

                                                    if showSentenceTranslationHint,
                                                       let trans = item.completedSentenceTranslation?.trimmingCharacters(in: .whitespacesAndNewlines),
                                                       !trans.isEmpty {
                                                        Text(trans)
                                                            .font(AppTypography.exampleTranslation)
                                                            .foregroundStyle(QuizPalette.secondaryInk)
                                                            .lineSpacing(AppTypography.readingLineSpacing)
                                                    }
                                                }
                                                .padding(14)
                                                .background(QuizPalette.cardSurface)
                                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .stroke(QuizPalette.cardBorder, lineWidth: 1)
                                                )
                                            }

                                            QuizWritingInputBox(
                                                text: $userAnswer,
                                                focusBinding: $isFieldFocused,
                                                isEditable: sessionState.canSubmitAnswer,
                                                feedbackState: writingFeedbackState(),
                                                accessibilityID: "quiz_answer_textfield",
                                                onSubmit: {
                                                    if isCheckButtonEnabled {
                                                        checkAnswer(for: item)
                                                    }
                                                }
                                            )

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
                                                            .accessibilityIdentifier("quiz_hint_button")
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
                                                       !showSentenceTranslationHint,
                                                       let trans = item.completedSentenceTranslation?.trimmingCharacters(in: .whitespacesAndNewlines),
                                                       !trans.isEmpty {
                                                        Button {
                                                            showSentenceTranslationHint = true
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
                                                        .accessibilityIdentifier("quiz_translation_hint_button")
                                                    }
                                                }
                                            }
                                        } else {
                                            let letters = ["A", "B", "C", "D"]
                                            VStack(spacing: 10) {
                                                ForEach(Array(item.multipleChoiceOptions.enumerated()), id: \.offset) { idx, option in
                                                    let letter = idx < letters.count ? letters[idx] : "•"
                                                    let isSelected = (selectedMultipleChoiceOption == option)
                                                    let optState: QuizOptionVisualState = {
                                                        if sessionState.isShowingFeedback {
                                                            let isOptionCorrect = item.mode.expectsEnglishChoice
                                                                ? (QuizEngine.normalizeContextualAnswer(option) == QuizEngine.normalizeContextualAnswer(item.expectedAnswer))
                                                                : QuizEngine.evaluateMultipleChoice(selectedOption: option, correctMeaning: item.expectedAnswer)
                                                            if isOptionCorrect {
                                                                return .correct
                                                            }
                                                            if isSelected && !(currentAnswerResult?.isSuccess ?? false) {
                                                                return .incorrect
                                                            }
                                                            return .neutral
                                                        }
                                                        return isSelected ? .selected : .neutral
                                                    }()

                                                    QuizMultipleChoiceOptionRow(
                                                        letter: letter,
                                                        text: option,
                                                        state: optState,
                                                        isInteractive: sessionState.canSubmitAnswer
                                                    ) {
                                                        guard sessionState.canSubmitAnswer else { return }
                                                        selectedMultipleChoiceOption = option
                                                    }
                                                }
                                            }
                                        }

                                        if let saveErr = saveErrorMessage {
                                            Text(saveErr)
                                                .font(AppTypography.settingsDescription)
                                                .foregroundStyle(QuizPalette.wrongInk)
                                                .padding(10)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .background(QuizPalette.wrongFill)
                                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        }
                                    }
                                    .padding(.horizontal, Theme.Spacing.medium)
                                    .padding(.top, 8)
                                    .padding(.bottom, 28)
                                }
                                .scrollDismissesKeyboard(.interactively)
                            }
                            .safeAreaInset(edge: .bottom) {
                                if sessionState.isShowingFeedback, let result = currentAnswerResult {
                                    let isLast = (currentIndex + 1 >= exerciseItems.count)
                                    let isPositive = (result == .correctFirstTry || result == .correctWithHint || result == .correctAfterReveal)
                                    let wrongExpected = (item.mode == .recognitionMeaning || item.mode == .listeningChooseMeaning) ? item.vietnameseMeaning : item.expectedAnswer
                                    let accent = PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
                                    let wordMatch = lookupWord(id: item.wordID)
                                    let pronDesc = wordMatch?.lexicalPronunciationDescriptor()
                                    let verifiedBannerIPA = (accent == .us)
                                        ? (pronDesc?.isUSVerified == true ? pronDesc?.usIPA : nil)
                                        : (pronDesc?.isUKVerified == true ? pronDesc?.ukIPA : nil)
                                    let fallbackIPA = verifiedBannerIPA ?? (pronDesc != nil ? nil : (item.ipa.isEmpty ? nil : IPAFormatter.preserveSourceIPA(item.ipa, includeSlashes: true)))
                                    let resolvedCompletedSentence = item.completedSentence ?? wordMatch?.exampleSentence

                                    QuizFeedbackBanner(
                                        isCorrect: isPositive,
                                        headline: isPositive ? "Chính xác!" : "Chưa đúng rồi!",
                                        correctAnswerText: isPositive ? nil : wrongExpected,
                                        meaningSummaryText: "\(item.targetWord) · \(item.vietnameseMeaning)",
                                        resolvedIPA: fallbackIPA,
                                        showIPAAfterAnswer: showIPADuringQuiz,
                                        completedSentence: resolvedCompletedSentence,
                                        completedSentenceTranslation: item.completedSentenceTranslation,
                                        highlightedAnswer: item.highlightedAnswerInSentence ?? item.expectedAnswer,
                                        continueButtonTitle: isLast ? "Hoàn thành" : "Câu tiếp theo",
                                        continueAccessibilityID: "quiz_next_button",
                                        onSpeak: {
                                            _ = audioService.speak(text: item.targetWord, accent: accent)
                                        },
                                        onContinue: {
                                            advanceToNextQuestion()
                                        }
                                    )
                                } else if sessionState == .answering {
                                    VStack(spacing: 10) {
                                        QuizPrimaryActionButton(
                                            title: "Kiểm tra",
                                            isEnabled: isCheckButtonEnabled
                                        ) {
                                            checkAnswer(for: item)
                                        }
                                        .accessibilityIdentifier("quiz_check_button")

                                        if pendingChallenge == nil || item.attemptNumber == 1 {
                                            Button {
                                                skipQuestion(for: item)
                                            } label: {
                                                Text(pendingChallenge != nil ? "Xem đáp án (sẽ hỏi lại)" : "Bỏ qua từ này")
                                                    .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .footnote))
                                                    .foregroundStyle(QuizPalette.secondaryInk)
                                                    .padding(.vertical, 4)
                                            }
                                            .buttonStyle(.borderless)
                                        }
                                    }
                                    .padding(.horizontal, Theme.Spacing.medium)
                                    .padding(.top, 10)
                                    .padding(.bottom, 12)
                                    .background(QuizPalette.canvasBackground.ignoresSafeArea(edges: .bottom))
                                }
                            }
                        } else {
                            emptyNoReviewWordsView
                        }
                    }
                }
            }
            .navigationBarHidden(true)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: sessionState)
            .onAppear {
                sessionStartedAt = Date()
                loadChallengeQuestionsIfNeeded()
                if let challenge = pendingChallenge {
                    SharedScreenTimeStore.shared.updateChallengeStatus(id: challenge.id, status: .inProgress)
                    SharedScreenTimeStore.shared.recordEvent(
                        name: "QUIZ_STARTED",
                        details: "challenge=\(challenge.id.uuidString.prefix(8)) rule=\(challenge.appLimitRuleID) questions=\(exerciseItems.count)"
                    )
                }
                if CommandLine.arguments.contains("-test_quiz_finish") && !hasNoEligibleReviewWords {
                    completedCorrectCount = max(1, exerciseItems.count)
                    incorrectCount = 0
                    answeredCount = max(1, exerciseItems.count)
                    completeQuizAndExecuteUnlock()
                } else if currentItem?.mode.isRecall == true {
                    isFieldFocused = true
                }
            }
            .onDisappear {
                audioService.stop()
            }
        }
    }

    private func writingFeedbackState() -> QuizOptionVisualState {
        guard sessionState.isShowingFeedback, let result = currentAnswerResult else {
            return .neutral
        }
        return result.isSuccess ? .correct : .incorrect
    }

    private var loadingView: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(QuizPalette.champagneGold)
                .scaleEffect(1.2)
            Text("Đang chuẩn bị bài kiểm tra...")
                .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .subheadline))
                .foregroundStyle(QuizPalette.primaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(Theme.Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyNoReviewWordsView: some View {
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
                if let onStartFirstLesson {
                    onStartFirstLesson()
                } else {
                    coordinator.activeQuizChallenge = nil
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: nil)
                    }
                }
            }
            .accessibilityIdentifier("shield_empty_start_learning_button")

            if pendingChallenge != nil && emergencyManager.canActivateEmergency() {
                Button("Thoát khẩn cấp (15 phút)") {
                    emergencyManager.activateEmergency()
                    coordinator.refreshPendingChallenges(rules: rules)
                    coordinator.activeQuizChallenge = nil
                    dismiss()
                }
                .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                .foregroundStyle(QuizPalette.wrongInk)
                .buttonStyle(.borderless)
            } else {
                Button("Đóng") {
                    coordinator.activeQuizChallenge = nil
                    dismiss()
                }
                .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                .foregroundStyle(QuizPalette.secondaryInk)
                .buttonStyle(.borderless)
            }
        }
        .padding(Theme.Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorStateView(message: String) -> some View {
        VStack(spacing: 16) {
            TactileIconBadge(
                systemName: "exclamationmark.triangle.fill",
                color: Theme.Colors.amberWarning,
                size: 56,
                depthHeight: 3.5
            )
            Text("Không thể tải câu hỏi")
                .font(AppTypography.cardTopicTitle)
                .foregroundStyle(QuizPalette.primaryInk)
            Text(message)
                .font(AppTypography.errorOrEmptyState)
                .foregroundStyle(QuizPalette.secondaryInk)
                .multilineTextAlignment(.center)
            QuizPrimaryActionButton(title: "Tải lại", isEnabled: true) {
                loadChallengeQuestionsIfNeeded(forceReload: true)
            }
            if emergencyManager.canActivateEmergency() {
                Button("Thoát khẩn cấp (15 phút)") {
                    emergencyManager.activateEmergency()
                    coordinator.activeQuizChallenge = nil
                    dismiss()
                }
                .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                .foregroundStyle(QuizPalette.wrongInk)
            }
        }
        .padding(Theme.Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func loadChallengeQuestionsIfNeeded(forceReload: Bool = false) {
        if let challenge = pendingChallenge, challenge.requiredQuestionCount <= 0 {
            sessionState = .error("Số câu hỏi không hợp lệ (\(challenge.requiredQuestionCount)).")
            return
        }
        if !forceReload && !exerciseItems.isEmpty {
            hasNoEligibleReviewWords = false
            if sessionState == .loading {
                sessionState = .answering
            }
            return
        }
        sessionState = .loading
        hasNoEligibleReviewWords = false

        let fallbackCount = SharedScreenTimeStore.shared.shieldQuizQuestionCount
        let targetCount = max(1, pendingChallenge?.requiredQuestionCount ?? (initialWords.isEmpty ? fallbackCount : initialWords.count))
        let learnedInitial = initialWords.filter { $0.memoryLevel != .newWord }
        if !learnedInitial.isEmpty {
            loadedWords = Array(learnedInitial.prefix(targetCount))
            let built = SessionPlanner.buildSmartScreenTimeQuizQueue(
                for: loadedWords,
                allPoolWords: learnedInitial + QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 30),
                preferSilentShortMode: true,
                seed: 42
            )
            exerciseItems = built
            initialQuestionCount = built.count
            sessionState = .answering
            return
        }

        let selected = QuizEngine.fetchWordsForShieldUnlock(context: modelContext, count: targetCount)
        if !selected.isEmpty {
            loadedWords = selected
            let distractors = QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 40)
            let built = SessionPlanner.buildSmartScreenTimeQuizQueue(
                for: selected,
                allPoolWords: selected + distractors,
                preferSilentShortMode: true,
                seed: 42
            )
            exerciseItems = built
            initialQuestionCount = built.count
            sessionState = .answering
        } else {
            // Không còn bất kỳ New Word fallback nào -> Hiển thị "Bạn chưa có từ để ôn" và dẫn về lượt học đầu tiên
            hasNoEligibleReviewWords = true
            exerciseItems = []
            initialQuestionCount = 0
        }
    }

    // MARK: - Shield Quiz Completion Summary View
    private var quizSummaryView: some View {
        let statusView = AnyView(
            VStack(spacing: 10) {
                if pendingChallenge == nil {
                    Text("Đã cập nhật tiến độ học tập.")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                        .foregroundStyle(QuizPalette.correctInk)
                        .multilineTextAlignment(.center)
                } else if isShieldVerifiedRemoved {
                    HStack(spacing: 8) {
                        ScrollingoInlineIcon("lock.open.fill", size: 17, color: QuizPalette.correctInk, accentColor: Theme.Colors.champagneGold)
                        #if canImport(FamilyControls) && canImport(ManagedSettings)
                        if let token = targetApplicationToken {
                            Label(token)
                                .labelStyle(.titleOnly)
                                .font(AppTypography.cardTopicTitle)
                                .foregroundStyle(QuizPalette.primaryInk)
                            Text("đã mở khóa")
                                .font(AppTypography.cardTopicTitle)
                                .foregroundStyle(QuizPalette.correctInk)
                        } else {
                            Text("\(targetAppName) đã mở khóa")
                                .font(AppTypography.cardTopicTitle)
                                .foregroundStyle(QuizPalette.correctInk)
                        }
                        #else
                        Text("\(targetAppName) đã mở khóa")
                            .font(AppTypography.cardTopicTitle)
                            .foregroundStyle(QuizPalette.correctInk)
                        #endif
                    }

                    if isRewardMonitoringActive {
                        Text("Thời gian thưởng: +\(max(1, effectiveRewardSeconds / 60)) phút")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(QuizPalette.midnightIndigo)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(QuizPalette.champagneGold)
                            .clipShape(Capsule())
                    } else if let unlockErr = unlockErrorText {
                        Text(unlockErr)
                            .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                            .foregroundStyle(Theme.Colors.amberWarning)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    Text(unlockErrorText ?? "Chưa thể gỡ khóa ứng dụng. Kết quả học của bạn đã được lưu.")
                        .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .subheadline))
                        .foregroundStyle(QuizPalette.wrongInk)
                        .multilineTextAlignment(.center)

                    Button {
                        retryUnlockOnly()
                    } label: {
                        Text("Thử mở khóa lại")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(QuizPalette.midnightIndigo)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(QuizPalette.champagneGold)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background((pendingChallenge == nil || isShieldVerifiedRemoved) ? QuizPalette.correctFill : QuizPalette.wrongFill)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        )

        return QuizCompletionSummaryView(
            subtitleText: pendingChallenge != nil
                ? "Bạn đã hoàn thành bài mở khóa \(targetAppName)."
                : "Bạn đã hoàn thành phiên ôn từ đã học.",
            completedQuestionsCount: answeredCount > 0 ? answeredCount : exerciseItems.count,
            correctCount: completedCorrectCount,
            reviewNeededCount: incorrectCount,
            studyDurationSeconds: elapsedStudySeconds,
            shieldStatusContent: statusView,
            onFinish: {
                coordinator.activeQuizChallenge = nil
                dismiss()
            }
        )
    }

    // MARK: - Submission & Unified Progress Sync

    private func checkAnswer(for item: ContextualExerciseItem) {
        guard sessionState.canSubmitAnswer else { return }
        guard !submittedItemIDs.contains(item.id) else { return }
        let elapsedSeconds = max(1, Int(Date().timeIntervalSince(currentItemShownAt).rounded()))
        let targetWord = lookupWord(id: item.wordID)
        let responseText: String
        let eval: ReviewResultType
        var recallErrorType: AnswerErrorType? = nil

        if item.mode.isRecall {
            let trimmed = trimmedUserAnswer
            guard !trimmed.isEmpty else { return }
            responseText = trimmed
            let knownInflections = targetWord.map { EnglishWordFormEngine.forms(for: $0).map(\.formText) } ?? []
            let outcome = AnswerEvaluator.evaluateContextualRecallDetailed(
                userAnswer: trimmed,
                expectedAnswer: item.expectedAnswer,
                targetWord: item.targetWord,
                acceptedAnswers: item.acceptedAnswers,
                knownInflections: knownInflections,
                hintLevel: currentUsedHint,
                isAfterReveal: item.isRetryAfterReveal
            )
            eval = outcome.resultType
            recallErrorType = outcome.errorType
        } else {
            guard let selected = selectedMultipleChoiceOption else { return }
            responseText = selected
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

        submittedItemIDs.insert(item.id)

        let store = SharedScreenTimeStore.shared
        let ruleIDLog = pendingChallenge?.appLimitRuleID ?? matchedRule?.id.uuidString.lowercased() ?? "practice"

        store.recordEvent(
            name: "CHECK_BUTTON_TAPPED",
            details: "questionID=\(item.id.uuidString.prefix(8)) index=\(currentIndex + 1)/\(exerciseItems.count) rule=\(ruleIDLog)"
        )
        sessionState = .checking
        saveErrorMessage = nil

        store.recordEvent(
            name: "ANSWER_VALIDATION_STARTED",
            details: "questionID=\(item.id.uuidString.prefix(8)) rule=\(ruleIDLog)"
        )

        currentAnswerResult = eval
        answeredCount += 1

        let distractors = QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 20)
        let poolWords = loadedWords + initialWords + distractors
        let policy = QuizEngine.applyShieldUnlockRetryPolicy(
            for: item,
            result: eval,
            isShieldUnlockMode: pendingChallenge != nil,
            into: &exerciseItems,
            currentIndex: currentIndex,
            poolMeanings: poolWords.map(\.vietnameseMeaning),
            poolEnglishTerms: poolWords.map(\.word),
            contextHistory: sessionContextHistory,
            targetWordObject: targetWord
        )
        if policy.completedItem {
            completedItemIDs.insert(item.id)
        }

        store.recordEvent(
            name: "ANSWER_VALIDATED",
            details: "questionID=\(item.id.uuidString.prefix(8)) result=\(eval.rawValue) isCorrect=\(eval.isSuccess) rule=\(ruleIDLog)"
        )

        if eval.isSuccess {
            completedCorrectCount += 1
            audioService.playSoundEffect(.correct)
            if hapticFeedbackEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } else {
            incorrectCount += 1
            audioService.playSoundEffect(.incorrect)
            if hapticFeedbackEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }

        var flaggedExtra = false
        if let targetWord {
            let eventKey = "\(sessionID.uuidString.lowercased()):\(item.id.uuidString.lowercased()):\(item.attemptNumber)"
            let outcome = srsEngine.applyLearningAttempt(
                to: targetWord,
                exerciseKind: item.mode.exerciseKind,
                result: eval,
                hintLevel: currentUsedHint.rawValue,
                timeTakenSeconds: Double(elapsedSeconds),
                userResponse: responseText,
                attemptNumber: item.attemptNumber,
                sessionType: pendingChallenge != nil ? "shieldUnlock" : "practice",
                sessionID: sessionID,
                eventKey: eventKey,
                senseID: targetWord.effectiveSenseKey,
                exampleID: item.exampleID,
                contextFingerprint: item.contextFingerprint,
                errorType: recallErrorType ?? .none
            )
            flaggedExtra = outcome.isFlaggedForExtraReview
            do {
                try modelContext.save()
                store.recordEvent(
                    name: "REVIEW_SAVED",
                    details: "questionID=\(item.id.uuidString.prefix(8)) wordID=\(targetWord.id.uuidString.prefix(8)) level=\(targetWord.memoryLevel.rawValue)"
                )
            } catch {
                saveErrorMessage = "Không thể lưu kết quả ôn tập: \(error.localizedDescription)"
            }
        } else {
            flaggedExtra = !eval.isSuccess
        }

        currentNeedsExtraReview = flaggedExtra
        isFieldFocused = false
        sessionState = eval.isSuccess ? .correct : .incorrect
    }

    private func lookupWord(id wordID: UUID) -> VocabularyWord? {
        if let matched = initialWords.first(where: { $0.id == wordID }) ?? loadedWords.first(where: { $0.id == wordID }) {
            return matched
        }
        var descriptor = FetchDescriptor<VocabularyWord>(
            predicate: #Predicate { $0.id == wordID }
        )
        descriptor.fetchLimit = 1
        return try? modelContext.fetch(descriptor).first
    }

    private func skipQuestion(for item: ContextualExerciseItem) {
        guard sessionState.canSubmitAnswer else { return }
        guard !submittedItemIDs.contains(item.id) else { return }
        let elapsedSeconds = max(1, Int(Date().timeIntervalSince(currentItemShownAt).rounded()))
        let targetWord = lookupWord(id: item.wordID)
        submittedItemIDs.insert(item.id)
        let store = SharedScreenTimeStore.shared
        let ruleIDLog = pendingChallenge?.appLimitRuleID ?? matchedRule?.id.uuidString.lowercased() ?? "practice"

        sessionState = .checking
        saveErrorMessage = nil

        currentAnswerResult = .revealed
        answeredCount += 1
        incorrectCount += 1

        let distractors = QuizEngine.fetchDistractorPoolWords(context: modelContext, limit: 20)
        let poolWords = loadedWords + initialWords + distractors
        let policy = QuizEngine.applyShieldUnlockRetryPolicy(
            for: item,
            result: .revealed,
            isShieldUnlockMode: pendingChallenge != nil,
            into: &exerciseItems,
            currentIndex: currentIndex,
            poolMeanings: poolWords.map(\.vietnameseMeaning),
            poolEnglishTerms: poolWords.map(\.word),
            contextHistory: sessionContextHistory,
            targetWordObject: targetWord
        )
        if policy.completedItem {
            completedItemIDs.insert(item.id)
        }
        currentNeedsExtraReview = true

        store.recordEvent(
            name: "ANSWER_VALIDATED",
            details: "questionID=\(item.id.uuidString.prefix(8)) result=revealed isCorrect=false rule=\(ruleIDLog)"
        )

        audioService.playSoundEffect(.incorrect)
        if hapticFeedbackEnabled {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }

        if let targetWord {
            let eventKey = "\(sessionID.uuidString.lowercased()):\(item.id.uuidString.lowercased()):\(item.attemptNumber):skip"
            _ = srsEngine.applyLearningAttempt(
                to: targetWord,
                exerciseKind: item.mode.exerciseKind,
                result: .revealed,
                timeTakenSeconds: Double(elapsedSeconds),
                userResponse: "SKIPPED",
                attemptNumber: item.attemptNumber,
                sessionType: pendingChallenge != nil ? "shieldUnlock" : "practice",
                sessionID: sessionID,
                eventKey: eventKey,
                senseID: targetWord.effectiveSenseKey,
                exampleID: item.exampleID,
                contextFingerprint: item.contextFingerprint,
                errorType: .forgotten
            )
            do {
                try modelContext.save()
                store.recordEvent(
                    name: "REVIEW_SAVED",
                    details: "questionID=\(item.id.uuidString.prefix(8)) wordID=\(targetWord.id.uuidString.prefix(8)) level=\(targetWord.memoryLevel.rawValue)"
                )
            } catch {
                saveErrorMessage = "Không thể lưu kết quả ôn tập: \(error.localizedDescription)"
            }
        }

        isFieldFocused = false
        sessionState = .skipped
    }

    private func advanceToNextQuestion() {
        let store = SharedScreenTimeStore.shared
        let ruleIDLog = pendingChallenge?.appLimitRuleID ?? matchedRule?.id.uuidString.lowercased() ?? "practice"

        if currentIndex + 1 < exerciseItems.count {
            currentIndex += 1
            userAnswer = ""
            selectedMultipleChoiceOption = nil
            currentUsedHint = .none
            showSentenceTranslationHint = false
            currentItemShownAt = Date()
            currentAnswerResult = nil
            currentNeedsExtraReview = false
            saveErrorMessage = nil
            sessionState = .answering
            let nextItem = exerciseItems[currentIndex]
            store.recordEvent(
                name: "QUESTION_ADVANCED",
                details: "nextQuestionID=\(nextItem.id.uuidString.prefix(8)) index=\(currentIndex + 1)/\(exerciseItems.count) rule=\(ruleIDLog)"
            )
            isFieldFocused = nextItem.mode.isRecall
        } else {
            completeQuizAndExecuteUnlock()
        }
    }

    private func completeQuizAndExecuteUnlock() {
        sessionCompletedAt = sessionCompletedAt ?? Date()
        guard !hasExecutedUnlock else {
            sessionState = .completed
            return
        }
        hasExecutedUnlock = true
        if pendingChallenge != nil {
            performUnlockTransaction()
        } else {
            isShieldVerifiedRemoved = true
        }
        VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
        sessionState = .completed
    }

    private func retryUnlockOnly() {
        performUnlockTransaction()
    }

    private func performUnlockTransaction() {
        let store = SharedScreenTimeStore.shared
        let result = coordinator.completeChallengeAndUnlock(
            pendingChallenge,
            fallbackRule: matchedRule,
            unlockManager: unlockManager
        )

        var shieldRemoved = true
        #if canImport(ManagedSettings)
        if !result.tokenData.isEmpty,
           let targetToken = try? PropertyListDecoder().decode(ApplicationToken.self, from: result.tokenData),
           let currentShielded = store.managedSettingsStore.shield.applications,
           currentShielded.contains(targetToken) {
            shieldRemoved = false
        }
        #endif
        isShieldVerifiedRemoved = shieldRemoved

        if !shieldRemoved {
            unlockErrorText = "Không thể gỡ khóa cho \(targetAppName). Vui lòng thử lại."
            isRewardMonitoringActive = false
            return
        }

        switch result.rewardOutcome {
        case .started:
            isRewardMonitoringActive = true
            unlockErrorText = nil
        case .failed(let reason):
            isRewardMonitoringActive = false
            unlockErrorText = "Đã gỡ khóa, nhưng chưa đồng bộ được chu kỳ thưởng (\(reason))."
        case .skippedNoAuthorization, .skippedNoValidRules:
            isRewardMonitoringActive = true
            unlockErrorText = nil
        default:
            isRewardMonitoringActive = true
            unlockErrorText = nil
        }
    }
}

