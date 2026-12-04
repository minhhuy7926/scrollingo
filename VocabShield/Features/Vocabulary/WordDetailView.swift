import SwiftUI
import SwiftData

public struct WordDetailView: View {
    public enum DetailSectionTab: String, CaseIterable, Identifiable {
        case definition = "Định nghĩa"
        case forms = "Dạng từ"
        case collocations = "Cụm từ"
        case idioms = "Thành ngữ"

        public var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable public var word: VocabularyWord

    @State private var selectedTab: DetailSectionTab = .definition
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    @ObservedObject private var audioService = AudioService.shared
    @AppStorage(AudioService.autoSpeakNewWordStorageKey) private var autoSpeakNewWord: Bool = true
    #if canImport(UIKit)
    @State private var preloadedIllustration: UIImage? = nil
    @State private var loadedIllustrationKey: String = ""
    #endif

    public init(word: VocabularyWord) {
        self.word = word
    }

    private var illustrationIdentityKey: String {
        "\(word.id.uuidString)|\(word.effectiveSenseKey)|\(word.customIllustrationFilename ?? "")|\(word.isIllustrationDisabled ?? false)|\(word.illustrationNeedsReview ?? false)"
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: Theme.Spacing.large) {
                headerCard

                Picker("Mục chi tiết", selection: $selectedTab) {
                    ForEach(DetailSectionTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                switch selectedTab {
                case .definition:
                    meaningCard
                    pronunciationCheckSection
                    exampleCard
                case .forms:
                    formsAndVariantsCard
                    threeStageMasteryCard
                    srsMetricsCard
                case .collocations:
                    collocationsTabCard
                case .idioms:
                    idiomsAndPatternsTabCard
                }

                actionButtons
                Spacer(minLength: 40)
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, Theme.Spacing.regular)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .navigationTitle(word.word)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingEditSheet = true
                } label: {
                    Text("Sửa")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.adaptiveGoldText)
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            EditWordSheet(word: word)
        }
        .confirmationDialog(
            "Xóa từ vựng",
            isPresented: $showingDeleteAlert,
            titleVisibility: .visible
        ) {
            Button("Xóa \"\(word.word)\"", role: .destructive) {
                let affectedTopics = word.topics
                word.topics = []
                modelContext.delete(word)
                for topic in affectedTopics {
                    topic.recalculateCachedSummary()
                }
                try? modelContext.save()
                VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                dismiss()
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bạn có chắc chắn muốn xóa từ vựng này cùng toàn bộ lịch sử ôn tập không?")
        }
        #if canImport(UIKit)
        .task(id: illustrationIdentityKey) {
            // Tải ảnh duy nhất 1 lần theo WordSense; chuyển tab Định nghĩa/Dạng từ/Cụm từ/Thành ngữ không tải lại (§4.3 & §7)
            guard loadedIllustrationKey != illustrationIdentityKey else { return }
            if let mem = VocabularyIllustrationService.shared.cachedMemoryImageIfAvailable(for: word) {
                preloadedIllustration = mem
                loadedIllustrationKey = illustrationIdentityKey
                return
            }
            guard VocabularyIllustrationService.shared.shouldShowIllustrationCard(for: word),
                  word.illustrationNeedsReview != true else {
                preloadedIllustration = nil
                loadedIllustrationKey = illustrationIdentityKey
                return
            }
            let image = await VocabularyIllustrationService.shared.loadIllustrationAsync(for: word)
            if !Task.isCancelled {
                preloadedIllustration = image
                loadedIllustrationKey = illustrationIdentityKey
            }
        }
        #endif
        .task(id: word.id) {
            guard autoSpeakNewWord, word.memoryLevel == .newWord else { return }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let kind: AudioPlaybackKind = word.isMultiWordPhrase ? .phrase : .word
            _ = audioService.speak(text: word.word, accent: PronunciationAccent.currentPreferred, kind: kind)
        }
        .onDisappear {
            audioService.stop()
            audioService.stopRecordingSpeech()
        }
    }

    private var pronunciationCheckSection: some View {
        InteractivePronunciationCheckCardView(
            targetWord: word.word,
            vietnameseMeaning: word.vietnameseMeaning,
            targetIPA: word.ipa,
            ipaUK: word.ipaUK,
            ipaUS: word.ipaUS,
            showHeaderTitle: true,
            audioService: audioService
        ) { result in
            let srs = SRSEngine()
            _ = srs.applyLearningAttempt(
                to: word,
                exerciseKind: .speaking,
                result: result.passed ? .correctFirstTry : .incorrect,
                userResponse: "\(result.recognizedTranscript) (\(result.accuracyPercent)%)",
                sessionType: "wordDetailPronunciation",
                pronunciationAccuracy: result.accuracyPercent
            )
            try? modelContext.save()
            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
        }
    }

    // MARK: - 1. Hero Header Card (Tap-to-Pronounce Illustration + Word + Readable IPA + POS/Level + Favorite)
    private var headerCard: some View {
        let preferredAccent = PronunciationAccent.currentPreferred
        let audioKind: AudioPlaybackKind = word.isMultiWordPhrase ? .phrase : .word
        let speakCurrentWord = {
            _ = audioService.speak(text: word.word, accent: preferredAccent, kind: audioKind)
        }

        return AppCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    #if canImport(UIKit)
                    if VocabularyIllustrationService.shared.hasDisplayableIllustration(for: word) {
                        WordInteractiveIllustrationTile(
                            word: word,
                            size: 102,
                            preloadedImage: preloadedIllustration,
                            onTapPronounce: speakCurrentWord
                        )
                    }
                    #endif

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 8) {
                            HStack(spacing: 6) {
                                Text(word.word)
                                    .font(AppTypography.studyCardPrimaryWord)
                                    .foregroundStyle(Color(hex: 0x0EA5E9))
                                    .fixedSize(horizontal: false, vertical: true)

                                Button(action: speakCurrentWord) {
                                    ScrollingoSpeakerIcon(
                                        isSpeaking: audioService.isSpeaking,
                                        size: 20,
                                        primaryColor: Theme.Colors.prepBlue
                                    )
                                    .frame(width: 44, height: 44)
                                    .background(Theme.Colors.prepBlueTint)
                                    .clipShape(Circle())
                                    .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Nghe phát âm từ \(word.word)")
                            }

                            Spacer(minLength: 4)

                            Button {
                                word.isFavorite.toggle()
                                try? modelContext.save()
                            } label: {
                                ScrollingoInlineIcon(
                                    word.isFavorite ? "heart.fill" : "heart",
                                    size: 16,
                                    color: word.isFavorite ? .white : Theme.Colors.adaptiveSecondaryText
                                )
                                .frame(width: 36, height: 36)
                                .contentShape(Circle())
                            }
                            .buttonStyle(
                                Tactile3DButtonStyle(
                                    fillColor: word.isFavorite ? Theme.Colors.coralRed : Theme.Colors.surface,
                                    depthColor: word.isFavorite ? Theme.Colors.coralRedDepth : Theme.Colors.tactileBorderBottom,
                                    borderColor: word.isFavorite ? nil : Theme.Colors.cardBorder,
                                    cornerRadius: 18,
                                    depthHeight: 2.5
                                )
                            )
                            .accessibilityLabel(word.isFavorite ? "Bỏ yêu thích từ \(word.word)" : "Đánh dấu yêu thích từ \(word.word)")
                        }

                        PronunciationIPABar(
                            word: word,
                            audioService: audioService,
                            compact: true,
                            showInlineSpeaker: false
                        )

                        FlowLayoutSpacing(spacing: 6) {
                            if !word.displayPartOfSpeech.isEmpty {
                                Text(word.displayPartOfSpeech)
                                    .font(AppTypography.partOfSpeech)
                                    .foregroundStyle(Theme.Colors.adaptiveGoldText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Theme.Colors.prepBlueTint)
                                    .clipShape(Capsule())
                            }

                            if let cefr = word.cefrLevel, !cefr.isEmpty {
                                Text(cefr.uppercased())
                                    .font(AppTypography.metadataLabel)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Theme.Colors.champagneGold.opacity(0.28))
                                    .clipShape(Capsule())
                            }

                            HStack(spacing: 5) {
                                MemoryLevelBadgeView(level: word.memoryLevel, size: 15)
                                Text(word.memoryLevel.fullVietnameseTitle)
                                    .font(AppTypography.metadataLabel)
                                    .foregroundStyle(word.isLearned ? Theme.Colors.emeraldSuccess : Theme.Colors.memoryNewWord)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background((word.isLearned ? Theme.Colors.emeraldSuccess : Theme.Colors.memoryNewWord).opacity(0.16))
                            .clipShape(Capsule())
                        }
                        .padding(.top, 2)
                    }
                }

                if word.isFlaggedForExtraReview || word.illustrationNeedsReview == true {
                    HStack(spacing: 10) {
                        if word.isFlaggedForExtraReview {
                            Text("Cần ôn thêm")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2))
                                .foregroundStyle(Theme.Colors.amberWarning)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Theme.Colors.amberWarning.opacity(0.16))
                                .clipShape(Capsule())
                        }
                        if word.illustrationNeedsReview == true {
                            Button {
                                VocabularyIllustrationService.shared.resetToDefaultIllustration(for: word)
                                try? modelContext.save()
                            } label: {
                                HStack(spacing: 5) {
                                    ScrollingoInlineIcon("arrow.triangle.2.circlepath", size: 13, color: Theme.Colors.adaptiveGoldText)
                                    Text("Cập nhật minh họa theo nghĩa mới")
                                        .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                                        .foregroundStyle(Theme.Colors.adaptiveGoldText)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 1.5 Learning Mastery & 5-Skill Memory Profile Card
    private var threeStageMasteryCard: some View {
        let profile = word.skillProfile
        let distinctCtxCount = word.distinctRecallContextHashes.count

        return AppCard {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                HStack {
                    Text("Hồ sơ ghi nhớ & kỹ năng")
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                    Spacer()

                    HStack(spacing: 5) {
                        MemoryLevelBadgeView(level: word.memoryLevel, size: 15)
                        Text(word.memoryLevel.fullVietnameseTitle)
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(word.isLearned ? Theme.Colors.emeraldSuccess : Theme.Colors.adaptiveGoldText)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        (word.isLearned ? Theme.Colors.emeraldSuccess : Theme.Colors.champagneGold)
                            .opacity(0.16)
                    )
                    .clipShape(Capsule())
                }

                VStack(spacing: 10) {
                    ForEach(VocabularySkillKind.allCases) { skill in
                        skillEvidenceRow(skill: skill, evidence: profile[skill])
                    }
                }

                if distinctCtxCount > 0 {
                    Text("Đã nhớ độc lập trong \(distinctCtxCount) ngữ cảnh khác nhau")
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.emeraldSuccess)
                } else if let learnedDate = word.learnedAt, word.isLearned {
                    Text("Đạt mức \(word.memoryLevel.fullVietnameseTitle) từ \(learnedDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.emeraldSuccess)
                }
            }
        }
    }

    private func skillEvidenceRow(skill: VocabularySkillKind, evidence: SkillEvidenceRecord) -> some View {
        let statusTint: Color = {
            switch evidence.status {
            case .unassessed: return Theme.Colors.mutedLavender
            case .needsPractice: return Theme.Colors.coralRed
            case .developing: return Theme.Colors.amberWarning
            case .strong: return Theme.Colors.emeraldSuccess
            }
        }()

        return HStack(spacing: 10) {
            ScrollingoVectorGlyph(
                systemName: skill.iconName,
                size: 18,
                primaryColor: statusTint,
                accentColor: statusTint.opacity(0.70)
            )
            .frame(width: 22)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(skill.displayTitle)
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Spacer(minLength: 6)
                    if let score = evidence.score, evidence.isAssessed {
                        Text("\(score)%")
                            .font(AppTypography.metadataLabel.monospacedDigit())
                            .foregroundStyle(statusTint)
                    } else {
                        Text(SkillAssessmentStatus.unassessed.displayTitle)
                            .font(AppTypography.settingsDescription)
                            .foregroundStyle(Theme.Colors.mutedLavender)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Theme.Colors.adaptiveTrack)
                            .clipShape(Capsule())
                    }
                }

                if let score = evidence.score, evidence.isAssessed {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Theme.Colors.adaptiveTrack)
                            Capsule()
                                .fill(statusTint)
                                .frame(width: max(4, geo.size.width * CGFloat(score) / 100.0))
                        }
                    }
                    .frame(height: 5)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(skill.displayTitle): \(evidence.displayScoreText)")
    }

    // MARK: - 2. Vietnamese Meaning Card
    private var meaningCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Định nghĩa")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                Text(word.vietnameseMeaning)
                    .font(AppTypography.primaryMeaning)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Giải thích")
                    .font(AppTypography.relatedPhraseGroupTitle)
                    .foregroundStyle(Theme.Colors.mutedLavender)
                    .padding(.top, 2)

                Text(word.detailedVietnameseExplanation)
                    .font(AppTypography.usageExplanation)
                    .lineSpacing(AppTypography.readingLineSpacing)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                if let pattern = word.effectiveUsagePattern, !pattern.isEmpty {
                    Divider()
                    Text("Cách dùng")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                        .padding(.top, 4)

                    HStack(spacing: 8) {
                        Text(pattern)
                            .font(AppTypography.usageExplanation)
                            .foregroundStyle(Theme.Colors.emeraldSuccess)
                        Spacer()
                        Button {
                            audioService.speak(text: pattern)
                        } label: {
                            ScrollingoSpeakerIcon(
                                isSpeaking: false,
                                size: 14,
                                primaryColor: Theme.Colors.adaptiveGoldText
                            )
                            .frame(width: 28, height: 28)
                            .background(Theme.Colors.adaptiveTrack)
                            .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Nghe mẫu cách dùng \(pattern)")
                    }
                }

                if let inSentence = word.inSentenceExplanation, !inSentence.isEmpty, inSentence != word.detailedVietnameseExplanation {
                    Divider()
                    Text("Trong câu này")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                        .padding(.top, 4)

                    Text(inSentence)
                        .font(AppTypography.usageExplanation)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }

                let pdfGuide = HuyForumPDFWorkbookCatalog.contextualGuide(for: word)
                let resolvedComparison = (word.usageComparisonNote?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? word.usageComparisonNote
                    : pdfGuide?.sectionOverview.keyDistinctionDetail

                if let comparison = resolvedComparison, !comparison.isEmpty {
                    Divider()
                    Text(pdfGuide?.sectionOverview.keyDistinctionTitle ?? "So sánh cách dùng")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.amberWarning)
                        .padding(.top, 4)

                    Text(comparison)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let trap = pdfGuide?.mistakeTrap {
                    Divider()
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Lỗi hay nhầm cần tránh")
                            .font(AppTypography.relatedPhraseGroupTitle)
                            .foregroundStyle(Theme.Colors.coralRed)
                            .padding(.top, 4)
                        Text("Sai: \(trap.incorrectSentence)")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .footnote))
                            .foregroundStyle(Theme.Colors.coralRed)
                        Text("Đúng: \(trap.correctedSentence)")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .footnote))
                            .foregroundStyle(Theme.Colors.learningGreenDepth)
                        Text(trap.grammarRuleSummary)
                            .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let situations = pdfGuide?.accessSituations, !situations.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Tình huống sử dụng thực tế")
                            .font(AppTypography.relatedPhraseGroupTitle)
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .padding(.top, 4)
                        ForEach(situations) { sit in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(sit.contextTitle): \(sit.exampleSentence)")
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Text(sit.vietnameseAnalysis)
                                    .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption2))
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }
                        }
                    }
                }

                if let passages = pdfGuide?.matchingPassages, !passages.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Trong đoạn văn mẫu")
                            .font(AppTypography.relatedPhraseGroupTitle)
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .padding(.top, 4)
                        ForEach(passages.prefix(2)) { passage in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(passage.title)
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                                    .foregroundStyle(Theme.Colors.prepBlue)
                                Text(passage.fullEnglishText)
                                    .font(AppTypography.settingsDescription)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Text(passage.fullVietnameseText)
                                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.Colors.adaptiveTrack.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                let verifiedSenses = SampleVocabularySeeder.builtInSenses(for: word.word)
                if verifiedSenses.count > 1 {
                    let siblingWords = fetchSiblingSenseWords()
                    Divider()
                    Text("Các nghĩa khác")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                        .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(verifiedSenses) { sense in
                            let matchingWord = siblingWords.first {
                                MultiSenseCoordinator.matchesSense(
                                    existing: $0,
                                    term: word.word,
                                    partOfSpeech: sense.partOfSpeech,
                                    vietnameseMeaning: sense.vietnameseMeaning,
                                    senseIdentifier: sense.senseIdentifier
                                )
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(sense.partOfSpeech)
                                        .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2))
                                        .foregroundStyle(Theme.Colors.adaptiveGoldText)
                                    Text("·")
                                        .foregroundStyle(Theme.Colors.mutedLavender)
                                    Text(sense.vietnameseMeaning)
                                        .font(Theme.Typography.bodyBold)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    Spacer()
                                    if let matchingWord {
                                        Text(matchingWord.memoryLevel.fullVietnameseTitle)
                                            .font(AppTypography.custom(.notoSansSemiBold, size: 10, relativeTo: .caption2))
                                            .foregroundStyle(matchingWord.id == word.id ? Theme.Colors.emeraldSuccess : Theme.Colors.adaptiveGoldText)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Theme.Colors.adaptiveTrack)
                                            .clipShape(Capsule())
                                    }
                                }
                                if !sense.explanation.isEmpty {
                                    Text(sense.explanation)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.Colors.adaptiveTrack.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                let displayCollocations = word.effectiveCollocations
                if !displayCollocations.isEmpty {
                    Divider()
                    Text("Cụm từ thường gặp")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                        .padding(.top, 4)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(displayCollocations, id: \.self) { collocation in
                                Button {
                                    audioService.speak(text: collocation)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(collocation)
                                        ScrollingoSpeakerIcon(
                                            isSpeaking: false,
                                            size: 12,
                                            primaryColor: Theme.Colors.adaptiveGoldText
                                        )
                                    }
                                    .font(AppTypography.relatedPhrase)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Theme.Colors.adaptiveTrack)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if let tip = word.commonMistakeTip, !tip.isEmpty {
                    Divider()
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon("exclamationmark.triangle.fill", size: 13, color: Theme.Colors.amberWarning)
                        Text("Lỗi dễ mắc")
                            .font(AppTypography.relatedPhraseGroupTitle)
                            .foregroundStyle(Theme.Colors.amberWarning)
                    }
                    .padding(.top, 4)

                    Text(tip)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }

                if !word.topics.isEmpty || !word.topicTags.isEmpty {
                    Divider()
                    if !word.topics.isEmpty {
                        Text("Bộ từ: \(word.topics.map(\.displayTitle).joined(separator: ", "))")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    }
                    if !word.topicTags.isEmpty {
                        Text("Chủ đề: \(word.topicTags.joined(separator: ", "))")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.adaptiveGoldText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 3. Example Sentence Carousel (Hỗ trợ đầy đủ danh sách câu ví dụ tách theo `|`)
    private var exampleCard: some View {
        let examples = word.displayExampleItems()
        return WordExamplesCarouselView(
            word: word,
            examples: examples,
            horizontalPadding: 0,
            onSpeakSentence: { sentence in
                let accent = PronunciationAccent.currentPreferred
                _ = audioService.speak(text: sentence, accent: accent, kind: .sentence)
            }
        )
    }

    // MARK: - 4. SRS Metrics Card
    private var srsMetricsCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                Text("Lịch ôn tập")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.mutedLavender)

                HStack {
                    metricColumn(label: "Cấp độ", value: "\(word.repetitionLevel)/5")
                    Spacer()
                    metricColumn(label: "Khoảng cách", value: "\(word.intervalDays) ngày")
                    Spacer()
                    metricColumn(label: "Đúng", value: "\(word.correctCount)")
                    Spacer()
                    metricColumn(label: "Sai", value: "\(word.incorrectCount)")
                }

                Divider()

                HStack {
                    Text("Lần ôn tiếp theo")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                    Spacer()
                    Text(word.nextReviewAt.formatted(date: .abbreviated, time: .shortened))
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
            }
        }
    }

    private func metricColumn(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(AppTypography.custom(.montserratSemiBold, size: 18, relativeTo: .headline, monospacedDigits: true))
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            Text(label)
                .font(AppTypography.custom(.notoSansMedium, size: 11.5, relativeTo: .caption2))
                .foregroundStyle(Theme.Colors.mutedLavender)
        }
    }

    // MARK: - 4.5 Focused Tab Cards (V26.0 / V26.2 §7 — Không lặp lại ảnh ở các tab)
    private var formsAndVariantsCard: some View {
        let forms = EnglishWordFormEngine.forms(for: word)
        return VStack(spacing: 14) {
            AppCard {
                WordFormsTimelineView(
                    forms: forms,
                    onSpeakForm: { spokenForm in
                        let accent = PronunciationAccent.currentPreferred
                        _ = audioService.speak(text: spokenForm, accent: accent, kind: .phrase)
                    }
                )
            }

            AppCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Ngữ cảnh & lưu ý")
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(Theme.Colors.mutedLavender)

                    HStack {
                        Text("Từ loại")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.mutedLavender)
                        Spacer()
                        Text(word.displayPartOfSpeech)
                            .font(Theme.Typography.bodyBold)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    }

                    if let cefr = word.cefrLevel, !cefr.isEmpty {
                        Divider()
                        HStack {
                            Text("Trình độ CEFR")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.mutedLavender)
                            Spacer()
                            Text(cefr.uppercased())
                                .font(Theme.Typography.bodyBold)
                                .foregroundStyle(Theme.Colors.adaptiveGoldText)
                        }
                    }

                    if let register = word.registerTag, !register.isEmpty {
                        Divider()
                        HStack {
                            Text("Văn phong")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.mutedLavender)
                            Spacer()
                            Text(register)
                                .font(Theme.Typography.bodyBold)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        }
                    }

                    if let tip = word.commonMistakeTip, !tip.isEmpty {
                        Divider()
                        HStack(spacing: 6) {
                            ScrollingoInlineIcon("exclamationmark.triangle.fill", size: 13, color: Theme.Colors.amberWarning)
                            Text("Lỗi dễ mắc")
                                .font(AppTypography.relatedPhraseGroupTitle)
                                .foregroundStyle(Theme.Colors.amberWarning)
                        }
                        Text(tip)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var collocationsTabCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Cụm từ đi kèm")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.mutedLavender)

                if word.collocations.isEmpty {
                    Text("Chưa có cụm từ đi kèm cho từ này.")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                } else {
                    ForEach(word.collocations, id: \.self) { collocation in
                        Button {
                            audioService.speak(text: collocation)
                        } label: {
                            HStack {
                                Text(collocation)
                                    .font(Theme.Typography.bodyBold)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Spacer()
                                ScrollingoSpeakerIcon(
                                    isSpeaking: false,
                                    size: 14,
                                    primaryColor: Theme.Colors.adaptiveGoldText
                                )
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let pattern = word.effectiveUsagePattern, !pattern.isEmpty {
                    Divider()
                    Text("Cấu trúc")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                    Text(pattern)
                        .font(Theme.Typography.bodyBold)
                        .foregroundStyle(Theme.Colors.emeraldSuccess)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var idiomsAndPatternsTabCard: some View {
        let idiomSenses = SampleVocabularySeeder.builtInSenses(for: word.word).filter {
            let pos = $0.partOfSpeech.lowercased()
            return pos.contains("idiom") || pos.contains("phrase") || pos.contains("thành ngữ")
        }

        return AppCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Thành ngữ & cấu trúc")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.mutedLavender)

                if let pattern = word.effectiveUsagePattern, !pattern.isEmpty {
                    Text(pattern)
                        .font(Theme.Typography.bodyBold)
                        .foregroundStyle(Theme.Colors.emeraldSuccess)
                }

                if !idiomSenses.isEmpty {
                    Divider()
                    ForEach(idiomSenses) { sense in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(sense.vietnameseMeaning)
                                .font(Theme.Typography.bodyBold)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            if !sense.explanation.isEmpty {
                                Text(sense.explanation)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.Colors.adaptiveTrack.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                } else if (word.effectiveUsagePattern ?? "").isEmpty {
                    Text("Chưa có thành ngữ riêng cho từ này.")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                }

                if let formal = word.writingExampleSentence, !formal.isEmpty {
                    Divider()
                    Text("Ví dụ học thuật")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                    Text("\"\(formal)\"")
                        .font(AppTypography.exampleSentence)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    if let formalTrans = word.writingExampleTranslation, !formalTrans.isEmpty {
                        Text(formalTrans)
                            .font(AppTypography.exampleTranslation)
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 5. Action Buttons (Delete)
    private var actionButtons: some View {
        Button(role: .destructive) {
            showingDeleteAlert = true
        } label: {
            HStack(spacing: 8) {
                ScrollingoInlineIcon("trash", size: 16, color: Theme.Colors.softRedError)
                Text("Xóa từ này")
            }
            .font(Theme.Typography.headline)
            .foregroundStyle(Theme.Colors.softRedError)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Theme.Colors.softRedError.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func fetchSiblingSenseWords() -> [VocabularyWord] {
        let trimmed = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [word] }
        let lower = trimmed.lowercased()
        let cap = lower.prefix(1).uppercased() + lower.dropFirst()
        let upper = trimmed.uppercased()
        let descriptor = FetchDescriptor<VocabularyWord>(
            predicate: #Predicate<VocabularyWord> { item in
                item.word == trimmed || item.word == lower || item.word == cap || item.word == upper
            }
        )
        let fetched = (try? modelContext.fetch(descriptor)) ?? []
        return fetched.isEmpty ? [word] : fetched
    }
}

// MARK: - V31.0 / V39.0 Reusable Pronunciation & UK/US IPA Bar

/// Thanh hiển thị IPA sạch đẹp, dễ đọc ngay dưới từ/cụm, nút nghe chuẩn giọng và chuyển đổi UK/US (hỗ trợ Dynamic Type & VoiceOver).
public struct PronunciationIPABar: View {
    public let word: VocabularyWord
    @ObservedObject public var audioService: AudioService
    public var compact: Bool = false
    public var showInlineSpeaker: Bool = true

    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue

    @MainActor
    public init(
        word: VocabularyWord,
        audioService: AudioService? = nil,
        compact: Bool = false,
        showInlineSpeaker: Bool = true
    ) {
        self.word = word
        self.audioService = audioService ?? .shared
        self.compact = compact
        self.showInlineSpeaker = showInlineSpeaker
    }

    private var selectedAccent: PronunciationAccent {
        PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
    }

    private var resolvedIPA: (text: String?, readingGuide: String?, soundTips: [String], accentLabel: String?, isFallback: Bool) {
        let desc = word.lexicalPronunciationDescriptor()
        switch selectedAccent {
        case .us:
            if desc.isUSVerified, let us = desc.usFamiliarIPA ?? desc.usIPA {
                return (us, desc.usReadingGuide, desc.vietnameseSoundTips(for: .us), "Anh–Mỹ (US)", false)
            }
            return (nil, nil, [], "Anh–Mỹ (US)", false)
        case .uk:
            if desc.isUKVerified, let uk = desc.ukFamiliarIPA ?? desc.ukIPA {
                return (uk, desc.ukReadingGuide, desc.vietnameseSoundTips(for: .uk), "Anh–Anh (UK)", false)
            }
            return (nil, nil, [], "Anh–Anh (UK)", false)
        }
    }

    private var audioKind: AudioPlaybackKind {
        word.isMultiWordPhrase ? .phrase : .word
    }

    private var speakVoiceOverLabel: String {
        if word.isMultiWordPhrase {
            return "Nghe phát âm cụm từ \(word.word) giọng \(selectedAccent.voiceOverName)"
        }
        return "Nghe phát âm từ \(word.word) giọng \(selectedAccent.voiceOverName)"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    ipaTextAndSpeakRow
                    if word.hasBothUKUSIPA || !compact {
                        accentPickerButtons
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    ipaTextAndSpeakRow
                    if word.hasBothUKUSIPA || !compact {
                        accentPickerButtons
                    }
                }
            }

            if let guide = resolvedIPA.readingGuide, !guide.isEmpty {
                Text("Đọc quen mắt: \(guide)")
                    .font(AppTypography.custom(.notoSansMedium, size: 13.5, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !compact {
                ForEach(resolvedIPA.soundTips, id: \.self) { tip in
                    Text(tip)
                        .font(AppTypography.custom(.notoSansRegular, size: 12.5, relativeTo: .caption))
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let feedback = audioService.lastPlaybackFeedback,
               let notice = feedback.fallbackNotice,
               feedback.succeeded {
                Text(notice)
                    .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption2))
                    .foregroundStyle(Theme.Colors.amberWarning)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let feedback = audioService.lastPlaybackFeedback,
                      let err = feedback.errorMessage,
                      !feedback.succeeded {
                Text(err)
                    .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption2))
                    .foregroundStyle(Theme.Colors.softRedError)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var ipaTextAndSpeakRow: some View {
        let showAccentBadge = resolvedIPA.isFallback || !(word.hasBothUKUSIPA || !compact)
        return HStack(spacing: 8) {
            if let ipa = resolvedIPA.text, !ipa.isEmpty {
                HStack(spacing: 6) {
                    if showAccentBadge, let label = resolvedIPA.accentLabel {
                        Text(label)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 10.5, relativeTo: .caption2))
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.Colors.prepBlueTint)
                            .clipShape(Capsule())
                    }
                    Text(ipa)
                        .font(AppTypography.ipaText)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Phiên âm \(resolvedIPA.accentLabel ?? "chuẩn") \(ipa)")
                }
            } else {
                Text(selectedAccent == .us ? PronunciationDescriptor.missingUSPlaceholder : PronunciationDescriptor.missingUKPlaceholder)
                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(selectedAccent == .us ? PronunciationDescriptor.missingUSPlaceholder : PronunciationDescriptor.missingUKPlaceholder)
            }

            if showInlineSpeaker {
                let strictAvailable = AudioService.isStrictVariantVoiceAvailable(selectedAccent)
                let pronDesc = word.lexicalPronunciationDescriptor()
                let isVerifiedVariant = (selectedAccent == .us) ? pronDesc.isUSVerified : pronDesc.isUKVerified
                let verifiedIPAForSpeak = (selectedAccent == .us) ? pronDesc.usIPA : pronDesc.ukIPA
                Button {
                    _ = audioService.speakStrictVariant(
                        text: word.word,
                        verifiedIPA: verifiedIPAForSpeak,
                        accent: selectedAccent,
                        kind: audioKind
                    )
                } label: {
                    HStack(spacing: 4) {
                        ScrollingoSpeakerIcon(
                            isSpeaking: audioService.isSpeaking,
                            size: compact ? 14 : 15,
                            primaryColor: audioService.isSpeaking ? .white : Theme.Colors.prepBlue
                        )
                        if word.isMultiWordPhrase && !compact {
                            Text("Cụm từ")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption2))
                        }
                    }
                    .foregroundStyle(audioService.isSpeaking ? .white : Theme.Colors.prepBlue)
                    .padding(.horizontal, compact ? 12 : 14)
                    .frame(minWidth: 42, minHeight: 36)
                    .contentShape(Capsule())
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: audioService.isSpeaking ? Theme.Colors.prepBlue : Theme.Colors.prepBlueTint,
                        depthColor: audioService.isSpeaking ? Theme.Colors.prepBlueDepth : Theme.Colors.prepBlue.opacity(0.32),
                        borderColor: Theme.Colors.prepBlue.opacity(0.35),
                        cornerRadius: 18,
                        depthHeight: 2.5
                    )
                )
                .disabled(!strictAvailable && !isVerifiedVariant)
                .accessibilityLabel(speakVoiceOverLabel)
            }
        }
    }

    private var accentPickerButtons: some View {
        HStack(spacing: 2) {
            ForEach(PronunciationAccent.allCases) { accent in
                let isSelected = (selectedAccent == accent)
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        preferredAccentRaw = accent.rawValue
                    }
                    _ = audioService.speak(text: word.word, accent: accent, kind: audioKind)
                } label: {
                    Text(accent.shortLabel)
                        .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2))
                        .foregroundStyle(isSelected ? .white : Theme.Colors.adaptiveSecondaryText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(isSelected ? Theme.Colors.prepBlue : Color.clear)
                        .clipShape(Capsule())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Chọn giọng \(accent.voiceOverName)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Theme.Colors.adaptiveTrack)
        .clipShape(Capsule())
    }
}

// MARK: - V39.0 Reusable Word Examples Carousel & Forms Timeline

/// Tô sáng từ mục tiêu và các biến thể ngữ pháp của từ ngay trong câu ví dụ bằng sắc xanh Sky Cyan nổi bật.
public func wordHighlightedSentenceText(
    sentence: String,
    word: VocabularyWord,
    highlightColor: Color = Color(hex: 0x0EA5E9)
) -> Text {
    let candidateForms = ([word.word] + EnglishWordFormEngine.forms(for: word).map(\.formText))
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
        .sorted { $0.count > $1.count }

    let nsSentence = sentence as NSString
    let fullNSRange = NSRange(location: 0, length: nsSentence.length)
    var matchedRange: Range<String.Index>? = nil
    for form in candidateForms {
        let escaped = NSRegularExpression.escapedPattern(for: form)
        let pattern = "(?<![\\p{L}\\p{N}])\(escaped)(?![\\p{L}\\p{N}])"
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: sentence, options: [], range: fullNSRange),
           let swiftRange = Range(match.range, in: sentence) {
            matchedRange = swiftRange
            break
        }
    }
    if matchedRange == nil {
        for form in candidateForms {
            if let swiftRange = sentence.range(of: form, options: [.caseInsensitive]) {
                matchedRange = swiftRange
                break
            }
        }
    }

    guard let range = matchedRange else {
        return Text(sentence).font(AppTypography.exampleSentence)
    }

    let prefix = String(sentence[..<range.lowerBound])
    let match = String(sentence[range])
    let suffix = String(sentence[range.upperBound...])

    return Text(prefix).font(AppTypography.exampleSentence)
        + Text(match).font(AppTypography.exampleTargetWordHighlight).foregroundColor(highlightColor)
        + Text(suffix).font(AppTypography.exampleSentence)
}

/// Carousel thẻ ví dụ vuốt ngang có chấm phân trang và loa phát âm từng câu giống app học ngoại ngữ hiện đại.
public struct WordExamplesCarouselView: View {
    public let word: VocabularyWord
    public let examples: [WordExampleCardItem]
    public var horizontalPadding: CGFloat = 16
    public let onSpeakSentence: (String) -> Void

    @State private var activeExampleIndex: Int? = 0

    public init(
        word: VocabularyWord,
        examples: [WordExampleCardItem],
        horizontalPadding: CGFloat = 16,
        onSpeakSentence: @escaping (String) -> Void
    ) {
        self.word = word
        self.examples = examples
        self.horizontalPadding = horizontalPadding
        self.onSpeakSentence = onSpeakSentence
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text("Ví dụ")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                Spacer()

                if examples.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(0..<examples.count, id: \.self) { idx in
                            let isActive = (activeExampleIndex ?? 0) == idx
                            Circle()
                                .fill(isActive ? Color(hex: 0x16A34A) : Theme.Colors.adaptiveTrack)
                                .frame(width: isActive ? 8 : 6, height: isActive ? 8 : 6)
                        }
                    }
                    .animation(.easeInOut(duration: 0.18), value: activeExampleIndex)
                }
            }
            .padding(.horizontal, horizontalPadding)

            if examples.isEmpty {
                HStack(spacing: 10) {
                    ScrollingoInlineIcon("quote.bubble", size: 16, color: Theme.Colors.mutedLavender)
                    Text("Chưa có câu ví dụ cho từ này.")
                        .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .subheadline))
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
                )
                .padding(.horizontal, horizontalPadding)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(Array(examples.enumerated()), id: \.offset) { idx, item in
                            exampleCard(item: item, index: idx)
                                .id(idx)
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    let peekMargin: CGFloat = examples.count > 1 ? 38 : 0
                                    return max(240, width - (horizontalPadding * 2) - peekMargin)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, horizontalPadding, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $activeExampleIndex)
            }
        }
    }

    private func exampleCard(item: WordExampleCardItem, index: Int) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                onSpeakSentence(item.sentence)
            } label: {
                ScrollingoSpeakerIcon(
                    isSpeaking: false,
                    size: 15,
                    primaryColor: Color(hex: 0x16A34A)
                )
                .frame(width: 30, height: 30)
                .background(Color(hex: 0xDCFCE7))
                .clipShape(Circle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Nghe câu ví dụ \(index + 1)")

            VStack(alignment: .leading, spacing: 6) {
                if let label = item.label, !label.isEmpty {
                    Text(label)
                        .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2))
                        .foregroundStyle(Color(hex: 0x0284C7))
                }

                wordHighlightedSentenceText(sentence: item.sentence, word: word)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(AppTypography.readingLineSpacing)

                if !item.translation.isEmpty {
                    Text(item.translation)
                        .font(AppTypography.exampleTranslation)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(AppTypography.readingLineSpacing)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
        )
    }
}

/// Dòng thời gian đánh số hiển thị "DẠNG VÀ BIẾN THỂ" (Singular / Plural / Past simple / Comparative...) kèm chạm để phát âm từng biến thể.
public struct WordFormsTimelineView: View {
    public let forms: [WordFormEntry]
    public var showHeader: Bool = true
    public let onSpeakForm: (String) -> Void

    public init(
        forms: [WordFormEntry],
        showHeader: Bool = true,
        onSpeakForm: @escaping (String) -> Void
    ) {
        self.forms = forms
        self.showHeader = showHeader
        self.onSpeakForm = onSpeakForm
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showHeader {
                Text("Dạng và biến thể")
                    .font(AppTypography.relatedPhraseGroupTitle)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(forms.enumerated()), id: \.element.id) { idx, entry in
                    let isLast = (idx == forms.count - 1)
                    Button {
                        onSpeakForm(entry.formText)
                    } label: {
                        HStack(alignment: .top, spacing: 14) {
                            VStack(spacing: 0) {
                                Text("\(entry.index)")
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote, monospacedDigits: true))
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    .frame(width: 26, height: 26)
                                    .background(Theme.Colors.adaptiveTrack)
                                    .clipShape(Circle())

                                if !isLast {
                                    Rectangle()
                                        .fill(Theme.Colors.cardBorder)
                                        .frame(width: 1.5, height: 42)
                                }
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.roleTitle)
                                    .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                                HStack(spacing: 8) {
                                    Text(entry.formText)
                                        .font(AppTypography.custom(.montserratSemiBold, size: 16.5, relativeTo: .headline))
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                                    ScrollingoSpeakerIcon(
                                        isSpeaking: false,
                                        size: 13,
                                        primaryColor: Color(hex: 0x0EA5E9).opacity(0.85)
                                    )
                                }

                                Text(entry.regularityTag)
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }
                            .padding(.top, 2)
                            .padding(.bottom, isLast ? 0 : 12)

                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(entry.roleTitle): \(entry.formText) \(entry.regularityTag). Nhấn để phát âm.")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
