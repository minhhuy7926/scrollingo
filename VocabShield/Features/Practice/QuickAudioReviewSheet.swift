import SwiftUI
import SwiftData

/// Bộ chọn từ ưu tiên cho Ôn nhanh 1 phút, Nghe rảnh tay & Kiểm tra phát âm:
/// CHỈ lấy các từ đã học (vượt qua `New Word`: `Familiar`, `Solid`, `Mastered`) trong các bộ đang bật:
/// Cần ôn thêm / chưa đạt phát âm -> Đã học đến hạn -> Đã học khác.
@MainActor
public enum QuickAudioReviewEngine {
    public static func selectWords(
        in context: ModelContext,
        limit: Int = 15,
        now: Date = Date()
    ) -> [VocabularyWord] {
        guard limit > 0 else { return [] }
        let descriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        let allWords = (try? context.fetch(descriptor)) ?? []
        let eligibleLearned = allWords.filter {
            $0.memoryLevel != .newWord && $0.isEligibleForActiveStudy
        }
        guard !eligibleLearned.isEmpty else { return [] }

        var chosen: [VocabularyWord] = []
        var seen = Set<UUID>()

        func appendBatch(_ batch: [VocabularyWord]) {
            for word in batch where chosen.count < limit {
                if seen.insert(word.id).inserted {
                    chosen.append(word)
                }
            }
        }

        // 1. Từ đã học đang ở Vững chưa đạt phát âm 80%, hoặc đang gắn Cần ôn thêm / chưa đạt phát âm
        let flaggedOrUnsaid = eligibleLearned
            .filter { $0.isFlaggedForExtraReview || !$0.isSpeakingPassed }
            .sorted { lhs, rhs in
                let lSolidNeedsSpeak = (lhs.memoryLevel == .solid && !lhs.isSpeakingPassed) ? 0 : 1
                let rSolidNeedsSpeak = (rhs.memoryLevel == .solid && !rhs.isSpeakingPassed) ? 0 : 1
                if lSolidNeedsSpeak != rSolidNeedsSpeak {
                    return lSolidNeedsSpeak < rSolidNeedsSpeak
                }
                return (lhs.lastReviewedAt ?? .distantPast) < (rhs.lastReviewedAt ?? .distantPast)
            }
        appendBatch(flaggedOrUnsaid)

        // 2. Từ đã học đang đến hạn ôn
        let due = eligibleLearned
            .filter { $0.nextReviewAt <= now }
            .sorted { $0.nextReviewAt < $1.nextReviewAt }
        appendBatch(due)

        // 3. Các từ đã học còn lại (ưu tiên lâu chưa ôn)
        let remaining = eligibleLearned
            .sorted { ($0.lastReviewedAt ?? $0.learnedAt ?? $0.createdAt) < ($1.lastReviewedAt ?? $1.learnedAt ?? $1.createdAt) }
        appendBatch(remaining)

        return chosen
    }

    nonisolated public static func flashcardFaceTransform(
        isFlipped: Bool,
        isFrontShowingMeaning: Bool
    ) -> (showingMeaningFace: Bool, termRotationDegrees: Double, meaningRotationDegrees: Double) {
        let showingMeaning = isFrontShowingMeaning ? !isFlipped : isFlipped
        return (
            showingMeaningFace: showingMeaning,
            termRotationDegrees: showingMeaning ? 180 : 0,
            meaningRotationDegrees: showingMeaning ? 0 : -180
        )
    }
}

/// Trung tâm Ôn tập Tích hợp cho các từ đã học (> New Word):
/// Gộp gọn 4 chế độ trên cùng một màn hình: Ôn đến hạn, Kiểm tra phát âm, Ôn nhanh 1 phút & Nghe rảnh tay.
public struct QuickAudioReviewSheet: View {
    public enum Mode: String, CaseIterable, Identifiable {
        case rapidOneMinute = "Lật thẻ"
        case speakingCheck = "Phát âm"
        case audioLoop = "Nghe"
        case dueReview = "Đến hạn"

        public var id: String { rawValue }
    }

    private struct FlashcardStepHistory {
        let wordID: UUID
        let remembered: Bool
        let previousIndex: Int
        let previousCorrectCount: Int
        let previousNeedsExtraReview: Bool?
        let previousMarkedNotRemembered: Bool?
        let previousLastReviewedAt: Date?
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var audioService = AudioService.shared
    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue

    private let singleMode: Bool
    private let onStartDueReviewSession: (() -> Void)?

    @State private var mode: Mode
    @State private var words: [VocabularyWord] = []
    @State private var flashcardDeck: [VocabularyWord] = []
    @State private var dueWordsPreview: [VocabularyWord] = []
    @State private var currentIndex: Int = 0
    @State private var isPlayingAudioLoop: Bool = false
    @AppStorage(AudioPlaybackSpeed.preferredSpeedStorageKey) private var preferredSpeedRaw: Double = Double(AudioPlaybackSpeed.x1_0.rawValue)
    @State private var audioLoopTask: Task<Void, Never>? = nil
    @State private var lastPromotedWordText: String? = nil

    // Quizlet Flashcard States
    @State private var isCardFlipped: Bool = false
    @State private var isFrontShowingMeaning: Bool = false
    @State private var cardDragOffset: CGSize = .zero
    @State private var knownWordIDs: Set<UUID> = []
    @State private var stillLearningWordIDs: Set<UUID> = []
    @State private var stepHistory: [FlashcardStepHistory] = []
    @State private var isRapidSummaryPresented: Bool = false
    @State private var isAutoPlayingFlashcards: Bool = false
    @State private var autoPlayTask: Task<Void, Never>? = nil
    @State private var isCommittingSwipe: Bool = false
    @State private var swipeCommitTask: Task<Void, Never>? = nil

    public init(
        initialMode: Mode = .rapidOneMinute,
        singleMode: Bool = false,
        onStartDueReviewSession: (() -> Void)? = nil
    ) {
        _mode = State(initialValue: initialMode)
        self.singleMode = singleMode
        self.onStartDueReviewSession = onStartDueReviewSession
    }

    private var selectedAccent: PronunciationAccent {
        PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
    }

    private var activeWordList: [VocabularyWord] {
        mode == .rapidOneMinute ? flashcardDeck : words
    }

    private var currentWord: VocabularyWord? {
        let list = activeWordList
        guard currentIndex >= 0 && currentIndex < list.count else { return nil }
        return list[currentIndex]
    }

    private var sheetHeaderTitle: String {
        guard singleMode else { return "Ôn tập" }
        switch mode {
        case .rapidOneMinute: return "Lật thẻ Flashcard"
        case .speakingCheck: return "Luyện phát âm IPA"
        case .audioLoop: return "Đài phát từ vựng"
        case .dueReview: return "Ôn tập"
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if !singleMode {
                    Picker("Chế độ ôn", selection: $mode) {
                        ForEach(Mode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Theme.Spacing.medium)
                    .padding(.top, 8)
                    .accessibilityIdentifier("quick_review_mode_picker")
                } else {
                    Spacer().frame(height: 2)
                }

                if words.isEmpty && dueWordsPreview.isEmpty {
                    emptyStateCard
                        .padding(.horizontal, Theme.Spacing.medium)
                    Spacer()
                } else {
                    switch mode {
                    case .dueReview:
                        dueReviewBody
                    case .speakingCheck:
                        speakingCheckBody
                    case .rapidOneMinute:
                        rapidReviewBody
                    case .audioLoop:
                        audioLoopBody
                    }
                }
            }
            .background(Theme.Colors.background.ignoresSafeArea())
            .navigationTitle(sheetHeaderTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") {
                        stopAllPlaybackAndTimers()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                reloadWords()
            }
            .onChange(of: mode) { _, newMode in
                stopAudioLoop()
                stopFlashcardAutoPlay()
                swipeCommitTask?.cancel()
                swipeCommitTask = nil
                isCommittingSwipe = false
                audioService.stopRecordingSpeech()
                currentIndex = 0
                isCardFlipped = false
                cardDragOffset = .zero
                lastPromotedWordText = nil
                if newMode == .rapidOneMinute {
                    resetRapidSession(withDeck: words)
                }
            }
            .onDisappear {
                stopAllPlaybackAndTimers()
            }
        }
    }

    private func reloadWords() {
        let loaded = QuickAudioReviewEngine.selectWords(in: modelContext, limit: 20)
        words = loaded
        flashcardDeck = loaded
        dueWordsPreview = QuizEngine.fetchWordsForReviewSession(context: modelContext, count: 15).words
    }

    // MARK: - Tab 1: Due Review Body

    private var dueReviewBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(dueWordsPreview.isEmpty ? "Chưa có từ đến hạn" : "\(dueWordsPreview.count) từ cần ôn")
                            .font(AppTypography.sectionHeading)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Text(dueWordsPreview.isEmpty ? "\(words.count) từ đã học sẵn sàng luyện lại" : "Ôn lại để giữ vững trí nhớ")
                            .font(AppTypography.settingsDescription)
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    }

                    Spacer(minLength: 8)

                    Button {
                        stopAllPlaybackAndTimers()
                        dismiss()
                        onStartDueReviewSession?()
                    } label: {
                        Text(dueWordsPreview.isEmpty ? "Ôn ngay" : "Bắt đầu")
                            .font(AppTypography.primaryButton)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.prepBlue,
                            depthColor: Theme.Colors.prepBlueDepth,
                            cornerRadius: 14,
                            depthHeight: 3.5
                        )
                    )
                    .accessibilityIdentifier("quick_review_start_due_session_button")
                }
                .padding(16)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
                )

                let previewList = dueWordsPreview.isEmpty ? words : dueWordsPreview
                if !previewList.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(previewList.prefix(12).enumerated()), id: \.element.id) { idx, w in
                            if idx > 0 {
                                Divider()
                                    .padding(.leading, 52)
                            }
                            HStack(spacing: 12) {
                                MemoryLevelBadgeView(level: w.memoryLevel, size: 30)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(w.word)
                                        .font(AppTypography.listVocabularyWord)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(w.vietnameseMeaning)
                                        .font(AppTypography.settingsDescription)
                                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Spacer(minLength: 4)

                                Button {
                                    _ = audioService.speak(
                                        text: w.word,
                                        accent: selectedAccent,
                                        kind: w.isMultiWordPhrase ? .phrase : .word
                                    )
                                } label: {
                                    ScrollingoSpeakerIcon(
                                        isSpeaking: false,
                                        size: 15,
                                        primaryColor: Theme.Colors.prepBlue
                                    )
                                    .frame(width: 34, height: 34)
                                    .background(Theme.Colors.prepBlueTint)
                                    .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                        }
                    }
                    .background(Theme.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
                    )
                }
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Audio Loop Body (Nghe rảnh tay + Trình phát có tua & transcript đồng bộ §4)

    private var audioLoopBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                if let word = currentWord {
                    let spokenTranscript = word.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? word.word
                        : word.exampleSentence

                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Từ \(currentIndex + 1)/\(words.count)")
                                .font(AppTypography.metadataLabel.monospacedDigit())
                                .foregroundStyle(Theme.Colors.prepBlue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Theme.Colors.prepBlueTint)
                                .clipShape(Capsule())

                            if word.isFlaggedForExtraReview {
                                Text("Cần ôn thêm")
                                    .font(AppTypography.metadataLabel)
                                    .foregroundStyle(Theme.Colors.streakOrangeDepth)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Theme.Colors.streakOrangeTint)
                                    .clipShape(Capsule())
                            }

                            Spacer()

                            Button {
                                preferredAccentRaw = (selectedAccent == .us ? PronunciationAccent.uk : .us).rawValue
                            } label: {
                                Text(selectedAccent == .us ? "Giọng Mỹ (US)" : "Giọng Anh (UK)")
                                    .font(AppTypography.metadataLabel)
                                    .foregroundStyle(Theme.Colors.prepBlue)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Theme.Colors.prepBlueTint)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text(word.word)
                                .font(AppTypography.studyCardPrimaryWord)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                .fixedSize(horizontal: false, vertical: true)

                            let ipa = word.displayFormattedIPA(for: selectedAccent, includeSlashes: true).text ?? ""
                            if !ipa.isEmpty {
                                Text(ipa)
                                    .font(AppTypography.ipaText)
                                    .foregroundStyle(Theme.Colors.prepBlue)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            if !word.displayPartOfSpeech.isEmpty {
                                Text(word.displayPartOfSpeech)
                                    .font(AppTypography.partOfSpeech)
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }
                        }

                        Text(word.vietnameseMeaning)
                            .font(AppTypography.primaryMeaning)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)

                    let selectedSpeed = AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw))
                    let speedBinding = Binding<AudioPlaybackSpeed>(
                        get: { AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw)) },
                        set: { newSpeed in preferredSpeedRaw = Double(newSpeed.rawValue) }
                    )

                    SeekableAudioPlayerControlCard(
                        listeningTitle: "Nghe câu ví dụ",
                        transcriptText: spokenTranscript,
                        translationText: word.exampleTranslation,
                        allowsTranscriptDisplay: true,
                        accent: selectedAccent,
                        playbackSpeed: speedBinding,
                        audioService: audioService,
                        onTogglePlayPause: {
                            _ = audioService.toggleSeekablePlayPause(
                                text: spokenTranscript,
                                accent: selectedAccent,
                                kind: word.exampleSentence.isEmpty ? (word.isMultiWordPhrase ? .phrase : .word) : .sentence,
                                rateMultiplier: selectedSpeed.rawValue
                            )
                        },
                        onSeekProgress: { progress in
                            audioService.configurePreviewMetadata(for: spokenTranscript, rateMultiplier: selectedSpeed.rawValue)
                            audioService.seekActivePlayback(toProgress: progress)
                        }
                    )
                }

                // Nghe từ mục tiêu ở tốc độ đang chọn
                HStack(spacing: 12) {
                    Spacer()

                    Button {
                        speakCurrentWordOnce()
                    } label: {
                        HStack(spacing: 5) {
                            ScrollingoSpeakerIcon(
                                isSpeaking: false,
                                size: 15,
                                primaryColor: Theme.Colors.prepBlue
                            )
                            Text("Nghe từ này (\(AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw)).displayLabel))")
                                .font(AppTypography.secondaryButton)
                        }
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 42)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.prepBlueTint,
                            depthColor: Theme.Colors.prepBlue.opacity(0.25),
                            borderColor: Theme.Colors.prepBlue.opacity(0.25),
                            cornerRadius: 14,
                            depthHeight: 2.5
                        )
                    )
                }

                HStack(spacing: 12) {
                    Button {
                        stepAudioIndex(-1)
                    } label: {
                        ScrollingoInlineIcon(
                            "backward.fill",
                            size: 18,
                            color: Theme.Colors.adaptivePrimaryText
                        )
                        .frame(width: 58, height: 50)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.surface,
                            depthColor: Theme.Colors.tactileBorderBottom,
                            borderColor: Theme.Colors.cardBorder,
                            cornerRadius: 16,
                            depthHeight: 3.5
                        )
                    )

                    Button {
                        toggleAudioLoop()
                    } label: {
                        HStack(spacing: 8) {
                            ScrollingoInlineIcon(
                                isPlayingAudioLoop ? "pause.fill" : "play.fill",
                                size: 16,
                                color: .white
                            )
                            Text(isPlayingAudioLoop ? "Tạm dừng" : "Phát tự động")
                                .font(AppTypography.primaryButton)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: isPlayingAudioLoop ? Theme.Colors.streakOrange : Theme.Colors.learningGreen,
                            depthColor: isPlayingAudioLoop ? Theme.Colors.streakOrangeDepth : Theme.Colors.learningGreenDepth,
                            cornerRadius: 16,
                            depthHeight: 4
                        )
                    )
                    .accessibilityIdentifier("quick_audio_toggle_button")

                    Button {
                        stepAudioIndex(1)
                    } label: {
                        ScrollingoInlineIcon(
                            "forward.fill",
                            size: 18,
                            color: Theme.Colors.adaptivePrimaryText
                        )
                        .frame(width: 58, height: 50)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.surface,
                            depthColor: Theme.Colors.tactileBorderBottom,
                            borderColor: Theme.Colors.cardBorder,
                            cornerRadius: 16,
                            depthHeight: 3.5
                        )
                    )
                }
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.bottom, 20)
        }
    }

    // MARK: - Quizlet-Style 3D Flashcard Deck Body

    @ViewBuilder
    private var rapidReviewBody: some View {
        if isRapidSummaryPresented {
            let totalReviewed = max(1, flashcardDeck.count)
            let masteryPercent = Int(round((Double(knownWordIDs.count) / Double(totalReviewed)) * 100.0))
            let remainingToLearn = flashcardDeck.filter { stillLearningWordIDs.contains($0.id) }

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(Theme.Colors.adaptiveTrack, lineWidth: 8)
                        .frame(width: 84, height: 84)
                    Circle()
                        .trim(from: 0, to: CGFloat(masteryPercent) / 100.0)
                        .stroke(Theme.Colors.learningGreen, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 84, height: 84)
                    Text("\(masteryPercent)%")
                        .font(AppTypography.custom(.montserratSemiBold, size: 20, relativeTo: .title3, monospacedDigits: true))
                        .foregroundStyle(Theme.Colors.learningGreenDepth)
                }

                Text(remainingToLearn.isEmpty ? "Thuộc trọn bộ thẻ!" : "Hoàn thành lượt lật thẻ!")
                    .font(AppTypography.custom(.montserratSemiBold, size: 21, relativeTo: .title3))
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                HStack(spacing: 12) {
                    summaryBadge(value: "\(knownWordIDs.count)", label: "Đã thuộc", color: Theme.Colors.learningGreenDepth, tint: Theme.Colors.learningGreenTint)
                    summaryBadge(value: "\(stillLearningWordIDs.count)", label: "Đang học", color: Theme.Colors.streakOrangeDepth, tint: Theme.Colors.streakOrangeTint)
                }

                if !remainingToLearn.isEmpty {
                    Button {
                        resetRapidSession(withDeck: remainingToLearn)
                    } label: {
                        Text("Ôn tiếp \(remainingToLearn.count) thẻ Đang học")
                            .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.prepBlue,
                            depthColor: Theme.Colors.prepBlueDepth,
                            cornerRadius: 16,
                            depthHeight: 3.5
                        )
                    )
                }

                Button {
                    resetRapidSession(withDeck: words)
                } label: {
                    Text("Lật lại toàn bộ (\(words.count) thẻ)")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                        .foregroundStyle(remainingToLearn.isEmpty ? .white : Theme.Colors.adaptivePrimaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: remainingToLearn.isEmpty ? Theme.Colors.learningGreen : Theme.Colors.surface,
                        depthColor: remainingToLearn.isEmpty ? Theme.Colors.learningGreenDepth : Theme.Colors.tactileBorderBottom,
                        borderColor: remainingToLearn.isEmpty ? nil : Theme.Colors.cardBorder,
                        cornerRadius: 15,
                        depthHeight: 3
                    )
                )
            }
            .padding(22)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
            )
            .padding(.horizontal, Theme.Spacing.medium)
            Spacer()
        } else if let word = currentWord {
            VStack(spacing: 14) {
                // Thanh đếm tiến độ kiểu Quizlet: Đang học (trái) · vị trí thẻ (giữa) · Đã thuộc (phải)
                VStack(spacing: 8) {
                    HStack {
                        HStack(spacing: 5) {
                            Text("\(stillLearningWordIDs.count)")
                                .font(AppTypography.custom(.montserratSemiBold, size: 13.5, relativeTo: .footnote, monospacedDigits: true))
                            Text("Đang học")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                        }
                        .foregroundStyle(Theme.Colors.streakOrangeDepth)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Theme.Colors.streakOrangeTint)
                        .clipShape(Capsule())

                        Spacer()

                        Text("\(currentIndex + 1) / \(max(1, flashcardDeck.count))")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline, monospacedDigits: true))
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                        Spacer()

                        HStack(spacing: 5) {
                            Text("Đã thuộc")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                            Text("\(knownWordIDs.count)")
                                .font(AppTypography.custom(.montserratSemiBold, size: 13.5, relativeTo: .footnote, monospacedDigits: true))
                        }
                        .foregroundStyle(Theme.Colors.learningGreenDepth)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Theme.Colors.learningGreenTint)
                        .clipShape(Capsule())
                    }

                    GeometryReader { geo in
                        let progress = CGFloat(currentIndex + 1) / CGFloat(max(1, flashcardDeck.count))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Theme.Colors.adaptiveTrack)
                            Capsule()
                                .fill(Theme.Colors.prepBlue)
                                .frame(width: max(8, geo.size.width * progress))
                        }
                    }
                    .frame(height: 5)
                }

                // Thẻ lật 3D Quizlet + Vuốt trái/phải
                Quizlet3DFlashcardView(
                    word: word,
                    accent: selectedAccent,
                    isFlipped: isCardFlipped,
                    isFrontShowingMeaning: isFrontShowingMeaning,
                    dragOffset: cardDragOffset,
                    onTapFlip: {
                        AudioService.shared.playUISound(.uiTap)
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                            isCardFlipped.toggle()
                        }
                    },
                    onSpeakTerm: {
                        _ = audioService.speak(
                            text: word.word,
                            accent: selectedAccent,
                            kind: word.isMultiWordPhrase ? .phrase : .word
                        )
                    },
                    onSpeakExample: {
                        guard !word.exampleSentence.isEmpty else { return }
                        _ = audioService.speak(
                            text: word.exampleSentence,
                            accent: selectedAccent,
                            kind: .sentence
                        )
                    }
                )
                .gesture(
                    DragGesture(minimumDistance: 14)
                        .onChanged { value in
                            guard !isCommittingSwipe else { return }
                            cardDragOffset = CGSize(width: value.translation.width, height: value.translation.height * 0.18)
                        }
                        .onEnded { value in
                            guard !isCommittingSwipe else { return }
                            if value.translation.width > 85 {
                                commitSwipeOutcome(for: word, remembered: true)
                            } else if value.translation.width < -85 {
                                commitSwipeOutcome(for: word, remembered: false)
                            } else {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                    cardDragOffset = .zero
                                }
                            }
                        }
                )

                // Hàng nút công cụ chuẩn Quizlet: Hoàn tác · Học lại (X) · Đã thuộc (✓) · Trộn/Đảo mặt
                HStack(spacing: 16) {
                    Button {
                        AudioService.shared.playUISound(.uiTap)
                        undoPreviousFlashcard()
                    } label: {
                        ScrollingoInlineIcon(
                            "arrow.uturn.backward",
                            size: 16,
                            color: stepHistory.isEmpty ? Theme.Colors.adaptiveSecondaryText.opacity(0.4) : Theme.Colors.adaptivePrimaryText
                        )
                        .frame(width: 44, height: 44)
                        .background(Theme.Colors.surface)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Theme.Colors.cardBorder, lineWidth: 1.2))
                    }
                    .buttonStyle(.plain)
                    .disabled(stepHistory.isEmpty || isCommittingSwipe)
                    .accessibilityLabel("Quay lại thẻ trước")

                    Spacer(minLength: 4)

                    Button {
                        commitSwipeOutcome(for: word, remembered: false)
                    } label: {
                        ScrollingoInlineIcon(
                            "xmark",
                            size: 21,
                            color: Theme.Colors.streakOrangeDepth
                        )
                        .frame(width: 60, height: 60)
                        .background(Theme.Colors.streakOrangeTint)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Theme.Colors.streakOrange.opacity(0.45), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(isCommittingSwipe)
                    .accessibilityLabel("Đang học, cần ôn lại")

                    Button {
                        commitSwipeOutcome(for: word, remembered: true)
                    } label: {
                        ScrollingoInlineIcon(
                            "checkmark",
                            size: 21,
                            color: .white
                        )
                        .frame(width: 60, height: 60)
                        .background(Theme.Colors.learningGreen)
                        .clipShape(Circle())
                        .shadow(color: Theme.Colors.learningGreenDepth.opacity(0.28), radius: 6, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)
                    .disabled(isCommittingSwipe)
                    .accessibilityLabel("Đã thuộc thẻ này")

                    Spacer(minLength: 4)

                    Menu {
                        Button {
                            stopFlashcardAutoPlay()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isFrontShowingMeaning.toggle()
                                isCardFlipped = false
                            }
                        } label: {
                            Label(
                                isFrontShowingMeaning ? "Mặt trước: Tiếng Anh" : "Mặt trước: Tiếng Việt",
                                systemImage: "arrow.left.arrow.right"
                            )
                        }

                        Button {
                            AudioService.shared.playUISound(.uiTap)
                            stopFlashcardAutoPlay()
                            var shuffled = flashcardDeck
                            shuffled.shuffle()
                            resetRapidSession(withDeck: shuffled)
                        } label: {
                            Label("Trộn ngẫu nhiên bộ thẻ", systemImage: "shuffle")
                        }

                        Button {
                            toggleFlashcardAutoPlay()
                        } label: {
                            Label(isAutoPlayingFlashcards ? "Dừng tự lật" : "Tự động lật & đọc", systemImage: isAutoPlayingFlashcards ? "pause.circle" : "play.circle")
                        }
                    } label: {
                        ScrollingoInlineIcon(
                            isAutoPlayingFlashcards ? "pause.fill" : "slider.horizontal.3",
                            size: 16,
                            color: isAutoPlayingFlashcards ? Theme.Colors.prepBlue : Theme.Colors.adaptivePrimaryText
                        )
                        .frame(width: 44, height: 44)
                        .background(isAutoPlayingFlashcards ? Theme.Colors.prepBlueTint : Theme.Colors.surface)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Theme.Colors.cardBorder, lineWidth: 1.2))
                    }
                    .accessibilityLabel("Tùy chọn thẻ lật")
                }
                .padding(.top, 2)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Spacing.medium)
        }
    }

    private func summaryBadge(value: String, label: String, color: Color, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(AppTypography.custom(.montserratSemiBold, size: 24, relativeTo: .title2, monospacedDigits: true))
                .foregroundStyle(color)
            Text(label)
                .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(tint)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var emptyStateCard: some View {
        VStack(spacing: 14) {
            TactileIconBadge(
                systemName: mode == .speakingCheck ? "mic.fill" : "sparkles",
                color: Theme.Colors.prepBlue,
                size: 56,
                depthHeight: 3.5
            )
            Text("Chưa có từ đã học")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            Text("Học vài từ mới trước để mở khóa ôn tập và luyện phát âm.")
                .font(AppTypography.errorOrEmptyState)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                .multilineTextAlignment(.center)

            Button {
                stopAllPlaybackAndTimers()
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: nil)
                }
            } label: {
                Text("Học từ mới")
                    .font(AppTypography.primaryButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 46)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.learningGreen,
                    depthColor: Theme.Colors.learningGreenDepth,
                    cornerRadius: 15,
                    depthHeight: 3
                )
            )
            .accessibilityIdentifier("quick_review_start_learning_button")
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Playback & Timer Helpers

    private func speakCurrentWordOnce() {
        guard let word = currentWord else { return }
        let speed = AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw))
        _ = audioService.speak(
            text: word.word,
            accent: selectedAccent,
            kind: word.isMultiWordPhrase ? .phrase : .word,
            speechRateMultiplier: speed.rawValue
        )
    }

    private func stepAudioIndex(_ delta: Int) {
        guard !words.isEmpty else { return }
        let next = (currentIndex + delta + words.count) % words.count
        currentIndex = next
        if isPlayingAudioLoop {
            stopAudioLoop()
            toggleAudioLoop()
        }
    }

    private func toggleAudioLoop() {
        if isPlayingAudioLoop {
            stopAudioLoop()
            return
        }
        guard !words.isEmpty else { return }
        isPlayingAudioLoop = true
        audioLoopTask = Task { @MainActor in
            while !Task.isCancelled && !words.isEmpty {
                let safeIndex = words.indices.contains(currentIndex) ? currentIndex : 0
                currentIndex = safeIndex
                let word = words[safeIndex]
                let rate = AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw)).rawValue
                let factor = 1.0 / max(0.5, Double(rate))
                _ = audioService.speak(
                    text: word.word,
                    accent: selectedAccent,
                    kind: word.isMultiWordPhrase ? .phrase : .word,
                    speechRateMultiplier: rate
                )
                try? await Task.sleep(nanoseconds: UInt64(1_500_000_000.0 * factor))
                if Task.isCancelled { break }
                if !word.exampleSentence.isEmpty {
                    _ = audioService.speak(
                        text: word.exampleSentence,
                        accent: selectedAccent,
                        kind: .sentence,
                        speechRateMultiplier: rate
                    )
                    try? await Task.sleep(nanoseconds: UInt64(2_300_000_000.0 * factor))
                } else {
                    try? await Task.sleep(nanoseconds: UInt64(900_000_000.0 * factor))
                }
                if Task.isCancelled || words.isEmpty { break }
                currentIndex = (currentIndex + 1) % words.count
            }
        }
    }

    private func stopAudioLoop() {
        isPlayingAudioLoop = false
        audioLoopTask?.cancel()
        audioLoopTask = nil
        audioService.stop()
    }

    private func toggleFlashcardAutoPlay() {
        if isAutoPlayingFlashcards {
            stopFlashcardAutoPlay()
            return
        }
        guard !flashcardDeck.isEmpty else { return }
        isAutoPlayingFlashcards = true
        autoPlayTask = Task {
            while !Task.isCancelled && !isRapidSummaryPresented && currentIndex < flashcardDeck.count {
                let word = flashcardDeck[currentIndex]
                await MainActor.run {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        isCardFlipped = false
                    }
                    _ = audioService.speak(
                        text: word.word,
                        accent: selectedAccent,
                        kind: word.isMultiWordPhrase ? .phrase : .word
                    )
                }
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                if Task.isCancelled { break }
                await MainActor.run {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                        isCardFlipped = true
                    }
                }
                try? await Task.sleep(nanoseconds: 1_900_000_000)
                if Task.isCancelled { break }
                await MainActor.run {
                    if currentIndex + 1 < flashcardDeck.count {
                        currentIndex += 1
                        isCardFlipped = false
                    } else {
                        stopFlashcardAutoPlay()
                    }
                }
            }
        }
    }

    private func stopFlashcardAutoPlay() {
        isAutoPlayingFlashcards = false
        autoPlayTask?.cancel()
        autoPlayTask = nil
    }

    private func resetRapidSession(withDeck newDeck: [VocabularyWord]) {
        stopFlashcardAutoPlay()
        swipeCommitTask?.cancel()
        swipeCommitTask = nil
        isCommittingSwipe = false
        flashcardDeck = newDeck.isEmpty ? words : newDeck
        knownWordIDs.removeAll()
        stillLearningWordIDs.removeAll()
        stepHistory.removeAll()
        currentIndex = 0
        isCardFlipped = false
        cardDragOffset = .zero
        isRapidSummaryPresented = false
    }

    private func commitSwipeOutcome(for word: VocabularyWord, remembered: Bool) {
        guard !isCommittingSwipe else { return }
        isCommittingSwipe = true
        stopFlashcardAutoPlay()
        let flyX: CGFloat = remembered ? 380 : -380
        withAnimation(.easeOut(duration: 0.16)) {
            cardDragOffset = CGSize(width: flyX, height: 0)
        }
        swipeCommitTask?.cancel()
        swipeCommitTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 140_000_000)
            guard !Task.isCancelled else { return }
            recordRapidOutcome(for: word, remembered: remembered)
            isCommittingSwipe = false
        }
    }

    private func recordRapidOutcome(for word: VocabularyWord, remembered: Bool) {
        let now = Date()
        stepHistory.append(FlashcardStepHistory(
            wordID: word.id,
            remembered: remembered,
            previousIndex: currentIndex,
            previousCorrectCount: word.correctCount,
            previousNeedsExtraReview: word.needsExtraReview,
            previousMarkedNotRemembered: word.isMarkedNotRememberedInSession,
            previousLastReviewedAt: word.lastReviewedAt
        ))
        if remembered {
            knownWordIDs.insert(word.id)
            stillLearningWordIDs.remove(word.id)
            word.needsExtraReview = false
            word.isMarkedNotRememberedInSession = false
            word.correctCount += 1
            word.lastReviewedAt = now
            _ = audioService.playSoundEffect(.correct)
        } else {
            stillLearningWordIDs.insert(word.id)
            knownWordIDs.remove(word.id)
            word.needsExtraReview = true
            word.lastReviewedAt = now
            _ = audioService.playSoundEffect(.incorrect)
        }
        try? modelContext.save()

        cardDragOffset = .zero
        isCardFlipped = false
        if currentIndex + 1 < flashcardDeck.count {
            currentIndex += 1
        } else {
            isRapidSummaryPresented = true
        }
    }

    private func undoPreviousFlashcard() {
        stopFlashcardAutoPlay()
        swipeCommitTask?.cancel()
        swipeCommitTask = nil
        isCommittingSwipe = false
        guard let last = stepHistory.popLast() else { return }
        if last.remembered {
            knownWordIDs.remove(last.wordID)
        } else {
            stillLearningWordIDs.remove(last.wordID)
        }
        if let revertedWord = flashcardDeck.first(where: { $0.id == last.wordID })
            ?? words.first(where: { $0.id == last.wordID }) {
            revertedWord.correctCount = last.previousCorrectCount
            revertedWord.needsExtraReview = last.previousNeedsExtraReview
            revertedWord.isMarkedNotRememberedInSession = last.previousMarkedNotRemembered
            revertedWord.lastReviewedAt = last.previousLastReviewedAt
            try? modelContext.save()
        }
        isRapidSummaryPresented = false
        cardDragOffset = .zero
        isCardFlipped = false
        currentIndex = min(max(0, last.previousIndex), max(0, flashcardDeck.count - 1))
    }

    // MARK: - Speaking Pronunciation Check Body

    private var speakingCheckBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                if let promoted = lastPromotedWordText {
                    HStack(spacing: 8) {
                        ScrollingoInlineIcon("crown.fill", size: 15, color: Theme.Colors.champagneGold)
                        Text("\"\(promoted)\" đã lên bậc Thạo")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 13.5, relativeTo: .footnote))
                            .foregroundStyle(Theme.Colors.learningGreenDepth)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.Colors.learningGreenTint)
                    .clipShape(Capsule())
                }

                if let word = currentWord {
                    VStack(spacing: 18) {
                        HStack(spacing: 8) {
                            Text("\(currentIndex + 1) / \(words.count)")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote, monospacedDigits: true))
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                            Spacer()

                            if word.isSpeakingPassed {
                                HStack(spacing: 4) {
                                    ScrollingoInlineIcon("checkmark.circle.fill", size: 13, color: Theme.Colors.learningGreenDepth)
                                    Text("Đã đạt")
                                        .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption))
                                        .foregroundStyle(Theme.Colors.learningGreenDepth)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Theme.Colors.learningGreenTint)
                                .clipShape(Capsule())
                            }

                            MemoryLevelBadgeView(level: word.memoryLevel, size: 24)
                        }

                        VStack(spacing: 6) {
                            Text(word.word)
                                .font(AppTypography.studyCardPrimaryWord)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)

                            let ipa = word.displayFormattedIPA(for: selectedAccent, includeSlashes: true).text ?? ""
                            if !ipa.isEmpty {
                                Text(ipa)
                                    .font(AppTypography.ipaText)
                                    .foregroundStyle(Theme.Colors.prepBlue)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Text(word.vietnameseMeaning)
                                .font(AppTypography.primaryMeaning)
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)

                        Divider()

                        InteractivePronunciationCheckCardView(
                            targetWord: word.word,
                            vietnameseMeaning: word.vietnameseMeaning,
                            targetIPA: word.ipa,
                            ipaUK: word.ipaUK,
                            ipaUS: word.ipaUS,
                            showHeaderTitle: false,
                            showsContainerBackground: false,
                            audioService: audioService
                        ) { result in
                            let srs = SRSEngine()
                            let beforeLevel = word.memoryLevel
                            _ = srs.applyLearningAttempt(
                                to: word,
                                exerciseKind: .speaking,
                                result: result.passed ? .correctFirstTry : .incorrect,
                                userResponse: "\(result.recognizedTranscript) (\(result.accuracyPercent)%)",
                                sessionType: "pronunciationPractice",
                                pronunciationAccuracy: result.accuracyPercent
                            )
                            try? modelContext.save()
                            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                            if beforeLevel != .mastered && word.memoryLevel == .mastered {
                                lastPromotedWordText = word.word
                            } else {
                                lastPromotedWordText = nil
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(Theme.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
                    )

                    if words.count > 1 {
                        HStack(spacing: 12) {
                            Button {
                                audioService.stopRecordingSpeech()
                                lastPromotedWordText = nil
                                stepAudioIndex(-1)
                            } label: {
                                HStack(spacing: 6) {
                                    ScrollingoInlineIcon("chevron.left", size: 14, color: Theme.Colors.adaptivePrimaryText)
                                    Text("Trước")
                                }
                                .font(AppTypography.custom(.notoSansSemiBold, size: 14.5, relativeTo: .subheadline))
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                            }
                            .buttonStyle(
                                Tactile3DButtonStyle(
                                    fillColor: Theme.Colors.surface,
                                    depthColor: Theme.Colors.tactileBorderBottom,
                                    borderColor: Theme.Colors.cardBorder,
                                    cornerRadius: 14,
                                    depthHeight: 2.5
                                )
                            )

                            Button {
                                audioService.stopRecordingSpeech()
                                lastPromotedWordText = nil
                                stepAudioIndex(1)
                            } label: {
                                HStack(spacing: 6) {
                                    Text("Tiếp")
                                    ScrollingoInlineIcon("chevron.right", size: 14, color: .white)
                                }
                                .font(AppTypography.custom(.notoSansSemiBold, size: 14.5, relativeTo: .subheadline))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                            }
                            .buttonStyle(
                                Tactile3DButtonStyle(
                                    fillColor: Theme.Colors.prepBlue,
                                    depthColor: Theme.Colors.prepBlueDepth,
                                    cornerRadius: 14,
                                    depthHeight: 2.5
                                )
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.bottom, 24)
        }
    }

    private func stopAllPlaybackAndTimers() {
        swipeCommitTask?.cancel()
        swipeCommitTask = nil
        isCommittingSwipe = false
        stopAudioLoop()
        stopFlashcardAutoPlay()
        audioService.stopRecordingSpeech()
    }
}

private struct Quizlet3DFlashcardView: View {
    let word: VocabularyWord
    let accent: PronunciationAccent
    let isFlipped: Bool
    let isFrontShowingMeaning: Bool
    let dragOffset: CGSize
    let onTapFlip: () -> Void
    let onSpeakTerm: () -> Void
    let onSpeakExample: () -> Void

    private var swipeTint: Color? {
        if dragOffset.width > 28 { return Theme.Colors.learningGreen }
        if dragOffset.width < -28 { return Theme.Colors.streakOrange }
        return nil
    }

    var body: some View {
        let transform = QuickAudioReviewEngine.flashcardFaceTransform(
            isFlipped: isFlipped,
            isFrontShowingMeaning: isFrontShowingMeaning
        )
        ZStack {
            frontTermFace
                .opacity(transform.showingMeaningFace ? 0 : 1)
                .rotation3DEffect(.degrees(transform.termRotationDegrees), axis: (x: 0, y: 1, z: 0), perspective: 0.55)

            backDefinitionFace
                .opacity(transform.showingMeaningFace ? 1 : 0)
                .rotation3DEffect(.degrees(transform.meaningRotationDegrees), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .overlay(alignment: .topLeading) {
            if dragOffset.width > 35 {
                Text("Đã thuộc")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.learningGreenDepth)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.Colors.learningGreenTint)
                    .clipShape(Capsule())
                    .padding(18)
            }
        }
        .overlay(alignment: .topTrailing) {
            if dragOffset.width < -35 {
                Text("Đang học")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.streakOrangeDepth)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.Colors.streakOrangeTint)
                    .clipShape(Capsule())
                    .padding(18)
            }
        }
        .offset(x: dragOffset.width, y: dragOffset.height)
        .rotationEffect(.degrees(Double(dragOffset.width / 22.0)))
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onTapGesture {
            onTapFlip()
        }
    }

    private var frontTermFace: some View {
        cardShell {
            VStack(spacing: 12) {
                HStack {
                    MemoryLevelBadgeView(level: word.memoryLevel, size: 26)
                    Spacer()
                    Button(action: onSpeakTerm) {
                        ScrollingoSpeakerIcon(
                            isSpeaking: false,
                            size: 17,
                            primaryColor: Theme.Colors.prepBlue
                        )
                        .frame(width: 38, height: 38)
                        .background(Theme.Colors.prepBlueTint)
                        .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 8)

                Text(word.word)
                    .font(AppTypography.studyCardPrimaryWord)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                let ipa = word.displayFormattedIPA(for: accent, includeSlashes: true).text ?? ""
                if !ipa.isEmpty {
                    Text(ipa)
                        .font(AppTypography.ipaText)
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !word.displayPartOfSpeech.isEmpty {
                    Text(word.displayPartOfSpeech)
                        .font(AppTypography.partOfSpeech)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                }

                Spacer(minLength: 8)
            }
        }
    }

    private var backDefinitionFace: some View {
        cardShell {
            VStack(spacing: 12) {
                HStack {
                    Text(word.word)
                        .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .lineLimit(1)
                    Spacer()
                    if !word.exampleSentence.isEmpty {
                        Button(action: onSpeakExample) {
                            ScrollingoSpeakerIcon(
                                isSpeaking: false,
                                size: 16,
                                primaryColor: Theme.Colors.prepBlue
                            )
                            .frame(width: 36, height: 36)
                            .background(Theme.Colors.prepBlueTint)
                            .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer(minLength: 4)

                Text(word.vietnameseMeaning)
                    .font(AppTypography.primaryMeaning)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if !word.exampleSentence.isEmpty {
                    Divider()
                        .padding(.vertical, 4)

                    VStack(spacing: 5) {
                        Text(word.exampleSentence)
                            .font(AppTypography.exampleSentence)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            .multilineTextAlignment(.center)
                            .lineSpacing(AppTypography.readingLineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                        if !word.exampleTranslation.isEmpty {
                            Text(word.exampleTranslation)
                                .font(AppTypography.exampleTranslation)
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                .multilineTextAlignment(.center)
                                .lineSpacing(AppTypography.readingLineSpacing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Spacer(minLength: 4)
            }
        }
    }

    private func cardShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(22)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(swipeTint ?? Theme.Colors.cardBorder, lineWidth: swipeTint == nil ? 1.4 : 2.2)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Dedicated Practice Hub Tab ("Luyện tập" riêng biệt, không nhồi vào Trang chủ)

public struct PracticeHubView: View {
    private enum ActivePracticeModal: String, Identifiable {
        case flashcards
        case speaking
        case audioRadio
        case mistakesSession
        case listeningSession

        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var statsService = VocabularyStatisticsService.shared

    public var onSwitchToHomeStudy: (() -> Void)? = nil

    @State private var activeModal: ActivePracticeModal? = nil
    @State private var learnedWords: [VocabularyWord] = []
    @State private var mistakeWords: [VocabularyWord] = []
    @State private var solidAwaitingSpeakCount: Int = 0

    public init(onSwitchToHomeStudy: (() -> Void)? = nil) {
        self.onSwitchToHomeStudy = onSwitchToHomeStudy
    }

    private var totalLearnedCount: Int {
        let snap = statsService.snapshot
        return max(learnedWords.count, snap.familiarCount + snap.solidCount + snap.masteredCount)
    }

    private var spotlightInfo: (title: String, subtitle: String, cta: String, target: ActivePracticeModal) {
        if !mistakeWords.isEmpty {
            return (
                "Ôn lại từ hay nhầm",
                "\(mistakeWords.count) từ cần luyện thêm để nhớ chắc hơn.",
                "Ôn lỗi sai ngay",
                .mistakesSession
            )
        }
        if solidAwaitingSpeakCount > 0 {
            return (
                "Luyện nói chuẩn giọng",
                "\(solidAwaitingSpeakCount) từ đang chờ bạn đọc to để lên Thạo.",
                "Luyện nói ngay",
                .speaking
            )
        }
        return (
            "Luyện nghe phản xạ",
            "Nghe câu tự nhiên và bắt nhanh từ khóa.",
            "Bắt đầu nghe",
            .listeningSession
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    // Header
                    HStack(alignment: .firstTextBaseline) {
                        Text("Luyện tập")
                            .font(AppTypography.screenTitle)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                        Spacer()

                        if totalLearnedCount > 0 {
                            Text("\(totalLearnedCount) từ đã học")
                                .font(AppTypography.metadataLabel.monospacedDigit())
                                .foregroundStyle(Theme.Colors.prepBlue)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(Theme.Colors.prepBlueTint)
                                .clipShape(Capsule())
                        }
                    }

                    // Thẻ Tiêu điểm Đề xuất (Nền xanh Cobalt đậm sang trọng + Mèo Cam Scrollingo)
                    spotlightHeroCard

                    if totalLearnedCount == 0 {
                        emptyLearnedCallout
                    }

                    // Nhóm 1: Rèn kỹ năng chủ động
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Rèn kỹ năng")
                            .font(AppTypography.sectionHeading)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                        practiceSkillRow(
                            title: "Các lỗi sai cũ",
                            subtitle: mistakeWords.isEmpty ? "Củng cố các từ dễ nhầm" : "\(mistakeWords.count) từ cần ôn lại",
                            skillKind: .mistakes,
                            badgeText: mistakeWords.isEmpty ? nil : "\(mistakeWords.count)"
                        ) {
                            AudioService.shared.playUISound(.stepAdvance)
                            activeModal = .mistakesSession
                        }

                        practiceSkillRow(
                            title: "Lật thẻ từ vựng",
                            subtitle: "Lật nhanh mặt nghĩa và ví dụ",
                            skillKind: .flashcards,
                            badgeText: nil
                        ) {
                            AudioService.shared.playUISound(.stepAdvance)
                            activeModal = .flashcards
                        }

                        practiceSkillRow(
                            title: "Luyện nghe",
                            subtitle: "Nghe câu đoán từ và chọn nghĩa",
                            skillKind: .listening,
                            badgeText: nil
                        ) {
                            AudioService.shared.playUISound(.stepAdvance)
                            activeModal = .listeningSession
                        }

                        practiceSkillRow(
                            title: "Luyện phát âm",
                            subtitle: "Đọc to từ để chấm điểm âm chuẩn",
                            skillKind: .speaking,
                            badgeText: solidAwaitingSpeakCount > 0 ? "\(solidAwaitingSpeakCount)" : nil
                        ) {
                            AudioService.shared.playUISound(.stepAdvance)
                            activeModal = .speaking
                        }
                    }

                    // Nhóm 2: Góc nghe thụ động
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Góc nghe thụ động")
                            .font(AppTypography.sectionHeading)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                        practiceSkillRow(
                            title: "Đài phát từ vựng",
                            subtitle: "Nghe liên tục từ và câu khi rảnh tay",
                            skillKind: .audioRadio,
                            badgeText: nil
                        ) {
                            AudioService.shared.playUISound(.stepAdvance)
                            activeModal = .audioRadio
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.Colors.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                refreshPracticeData()
            }
            .fullScreenCover(item: $activeModal, onDismiss: {
                refreshPracticeData()
            }) { modal in
                modalDestination(for: modal)
            }
        }
    }

    private var spotlightHeroCard: some View {
        let info = spotlightInfo
        return ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x0F296B), Color(hex: 0x1D4ED8)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(info.title)
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(info.subtitle)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Color.white.opacity(0.90))
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        if totalLearnedCount == 0 {
                            onSwitchToHomeStudy?()
                        } else {
                            activeModal = info.target
                        }
                    } label: {
                        Text(totalLearnedCount == 0 ? "Học từ đầu tiên" : info.cta)
                            .font(AppTypography.primaryButton)
                            .foregroundStyle(Color(hex: 0x0F296B))
                            .padding(.horizontal, 18)
                            .frame(minHeight: 42)
                            .background(Color(hex: 0x34D399))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color(hex: 0x059669))
                                    .offset(y: 3)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }

                Spacer(minLength: 4)

                ScrollingoMascotView(width: 84)
            }
            .padding(20)
        }
    }

    private var emptyLearnedCallout: some View {
        HStack(spacing: 12) {
            ScrollingoInlineIcon("sparkles", size: 18, color: Theme.Colors.prepBlue, accentColor: Theme.Colors.champagneGold)
            Text("Hoàn thành bài học đầu tiên ở Trang chủ để nạp từ đã học vào kho Luyện tập.")
                .font(AppTypography.settingsDescription)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
        )
    }

    private func practiceSkillRow(
        title: String,
        subtitle: String,
        skillKind: ScrollingoPracticeSkillKind,
        badgeText: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    ScrollingoPracticeSkillBadge(kind: skillKind, size: 46)

                    if let badgeText, !badgeText.isEmpty {
                        Text(badgeText)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2, monospacedDigits: true))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color(hex: 0xEF4444))
                            .clipShape(Capsule())
                            .offset(x: 6, y: -5)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(AppTypography.cardTopicTitle)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(subtitle)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                ScrollingoInlineIcon("chevron.right", size: 13, color: Theme.Colors.mutedLavender)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
            )
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.Colors.tactileBorderBottom)
                    .offset(y: 2)
            )
            .padding(.bottom, 2)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func modalDestination(for modal: ActivePracticeModal) -> some View {
        switch modal {
        case .flashcards:
            QuickAudioReviewSheet(initialMode: .rapidOneMinute, singleMode: true)
        case .speaking:
            QuickAudioReviewSheet(initialMode: .speakingCheck, singleMode: true)
        case .audioRadio:
            QuickAudioReviewSheet(initialMode: .audioLoop, singleMode: true)
        case .mistakesSession:
            let pool = mistakeWords.isEmpty ? Array(learnedWords.prefix(6)) : Array(mistakeWords.prefix(6))
            ThreeStageLearningSessionView(
                words: pool,
                title: "Ôn các lỗi sai cũ",
                mode: .review,
                onRequestFirstNewWordLesson: onSwitchToHomeStudy
            )
        case .listeningSession:
            ThreeStageLearningSessionView(
                words: Array(learnedWords.prefix(6)),
                title: "Luyện nghe ngữ cảnh",
                mode: .listeningPractice,
                onRequestFirstNewWordLesson: onSwitchToHomeStudy
            )
        }
    }

    private func refreshPracticeData() {
        let descriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.lastReviewedAt, order: .reverse)]
        )
        let allEligible = ((try? modelContext.fetch(descriptor)) ?? []).filter {
            $0.memoryLevel != .newWord && $0.isEligibleForActiveStudy
        }
        learnedWords = allEligible
        mistakeWords = allEligible
            .filter { $0.incorrectCount > 0 || $0.isFlaggedForExtraReview }
            .sorted { lhs, rhs in
                if lhs.isFlaggedForExtraReview != rhs.isFlaggedForExtraReview {
                    return lhs.isFlaggedForExtraReview && !rhs.isFlaggedForExtraReview
                }
                return lhs.incorrectCount > rhs.incorrectCount
            }
        solidAwaitingSpeakCount = allEligible.filter { $0.memoryLevel == .solid && !$0.isSpeakingPassed }.count
    }
}
