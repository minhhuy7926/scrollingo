import SwiftUI
import SwiftData

// MARK: - V56.0 / V57.0 New Word Familiarization Screen
/// Màn hình Học từ mới theo đúng thứ tự đọc & phân cấp V57.0 (Montserrat Semibold + Noto Sans):
/// Thứ tự chính bắt buộc trên thẻ: Từ vựng → IPA → Từ loại → Nghĩa → Cách dùng → Ví dụ → Bản dịch.
/// Các thông tin phụ (CEFR, bậc ghi nhớ, cụm từ liên quan, nghĩa khác) xếp ngay bên dưới, không phá vỡ thứ tự chính.
public struct NewWordFamiliarizationView: View {
    public let word: VocabularyWord
    public let currentStep: Int
    public let totalSteps: Int
    public let preferredCollectionName: String?
    @ObservedObject public var audioService: AudioService
    public let onClose: () -> Void
    public let onContinue: () -> Void
    public let onAlreadyKnow: (() -> Void)?

    @AppStorage("autoSpeakNewWord") private var autoSpeakNewWord: Bool = true
    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue
    @AppStorage(AudioPlaybackSpeed.preferredSpeedStorageKey) private var preferredSpeedRaw: Double = Double(AudioPlaybackSpeed.x1_0.rawValue)
    @State private var showMoreDetails: Bool = false
    @State private var audioStatusBanner: String? = nil

    private var selectedSpeed: AudioPlaybackSpeed {
        AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw))
    }

    private var speedBinding: Binding<AudioPlaybackSpeed> {
        Binding(
            get: { AudioPlaybackSpeed.nearest(to: Float(preferredSpeedRaw)) },
            set: { newSpeed in preferredSpeedRaw = Double(newSpeed.rawValue) }
        )
    }

    private var contextualExample: SampleVocabularySeeder.TopicExample {
        SampleVocabularySeeder.contextualExample(for: word, preferredCollectionName: preferredCollectionName)
    }

    private var selectedAccent: PronunciationAccent {
        PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
    }

    private var progressRatio: Double {
        guard totalSteps > 0 else { return 0 }
        return Double(min(currentStep + 1, totalSteps)) / Double(totalSteps)
    }

    public init(
        word: VocabularyWord,
        currentStep: Int,
        totalSteps: Int,
        preferredCollectionName: String? = nil,
        audioService: AudioService,
        onClose: @escaping () -> Void,
        onContinue: @escaping () -> Void,
        onAlreadyKnow: (() -> Void)? = nil
    ) {
        self.word = word
        self.currentStep = currentStep
        self.totalSteps = totalSteps
        self.preferredCollectionName = preferredCollectionName
        self.audioService = audioService
        self.onClose = onClose
        self.onContinue = onContinue
        self.onAlreadyKnow = onAlreadyKnow
    }

    private func speakTargetWordStrict(accent: PronunciationAccent, pronDesc: PronunciationDescriptor) {
        let kind: AudioPlaybackKind = word.isMultiWordPhrase ? .phrase : .word
        let verifiedIPA = (accent == .us) ? (pronDesc.isUSVerified ? pronDesc.usIPA : nil) : (pronDesc.isUKVerified ? pronDesc.ukIPA : nil)
        let fb = audioService.speakStrictVariant(
            text: word.word,
            verifiedIPA: verifiedIPA,
            accent: accent,
            kind: kind,
            speechRateMultiplier: selectedSpeed.rawValue
        )
        audioStatusBanner = fb.succeeded ? nil : fb.errorMessage
    }

    private func autoSpeakPreferredIfAvailable(pronDesc: PronunciationDescriptor) {
        let accent = selectedAccent
        let hasVerified = (accent == .us) ? pronDesc.isUSVerified : pronDesc.isUKVerified
        if hasVerified && AudioService.isStrictVariantVoiceAvailable(accent) {
            speakTargetWordStrict(accent: accent, pronDesc: pronDesc)
            return
        }
        let alternate: PronunciationAccent = (accent == .us) ? .uk : .us
        let altVerified = (alternate == .us) ? pronDesc.isUSVerified : pronDesc.isUKVerified
        if altVerified && AudioService.isStrictVariantVoiceAvailable(alternate) {
            speakTargetWordStrict(accent: alternate, pronDesc: pronDesc)
        }
    }

    public var body: some View {
        let contextual = contextualExample
        let exampleItems = word.displayExampleItems(
            contextualSentence: contextual.sentence,
            contextualTranslation: contextual.translation
        )
        let primaryExample = exampleItems.first
        let posDesc = word.lexicalPartOfSpeechDescriptor
        let pronDesc = word.lexicalPronunciationDescriptor(exampleSentence: primaryExample?.sentence)
        let wordForms = EnglishWordFormEngine.forms(for: word)
        let pdfGuide = HuyForumPDFWorkbookCatalog.contextualGuide(for: word)
        let alternativeSenses = LexicalMetadataResolver.verifiedAlternativeSenses(for: word)

        VStack(spacing: 0) {
            // 1. Tiêu đề "Học từ mới" và tiến độ phiên học
            familiarizationHeader

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Thẻ chính cột dọc đơn — Thứ tự đọc bắt buộc (§3):
                    // Từ vựng → IPA → Từ loại → Nghĩa → Cách dùng → Ví dụ → Bản dịch
                    VStack(alignment: .leading, spacing: 16) {
                        // 1. Từ hoặc cụm từ tiếng Anh (+ loa phát âm thích ứng độ rộng)
                        targetWordSection(pronDesc: pronDesc)

                        // 2. Khối "Phiên âm" (IPA Anh–Mỹ (US) & Anh–Anh (UK) + audio)
                        pronunciationSection(pronDesc: pronDesc)

                        // 3. Nhãn "Từ loại" đầy đủ tiếng Việt
                        partOfSpeechSection(posDesc: posDesc)

                        Rectangle()
                            .fill(QuizPalette.cardBorder.opacity(0.65))
                            .frame(height: 1)

                        // 4. Nghĩa tiếng Việt chính
                        meaningSection

                        // 5. Giải thích cách dùng & sắc thái nghĩa
                        usageExplanationSection(pdfGuide: pdfGuide)

                        // 6. Câu ví dụ tiếng Anh + 7. Bản dịch câu ví dụ
                        if let primaryExample {
                            primaryExampleAndTranslationSection(primaryExample, pronDesc: pronDesc)
                        }

                        // Thông tin phụ (CEFR & Bậc ghi nhớ) xếp sau chuỗi chính
                        secondaryMetadataRow
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(QuizPalette.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(QuizPalette.cardBorder, lineWidth: 1.3)
                    )

                    // 9. Cụm từ thường gặp, Cách dùng & Các cách dùng khác đã xác minh (cuộn dọc, không tự nâng bậc)
                    if !word.collocations.isEmpty || !(word.effectiveUsagePattern ?? "").isEmpty || pdfGuide != nil {
                        collocationsAndUsageSection(pdfGuide: pdfGuide)
                    }

                    if !alternativeSenses.isEmpty {
                        otherVerifiedSensesSection(alternativeSenses)
                    }

                    if exampleItems.count > 1 || !wordForms.isEmpty || combinedComparisonText(wordNote: word.effectiveUsageComparisonNote, guide: pdfGuide) != nil {
                        DisclosureGroup("Ví dụ bổ sung & biến thể từ", isExpanded: $showMoreDetails) {
                            VStack(alignment: .leading, spacing: 14) {
                                if exampleItems.count > 1 {
                                    WordExamplesCarouselView(
                                        word: word,
                                        examples: Array(exampleItems.dropFirst()),
                                        horizontalPadding: 0,
                                        onSpeakSentence: { sentence in
                                            _ = audioService.speak(text: sentence, accent: selectedAccent, kind: .sentence)
                                        }
                                    )
                                }

                                if !wordForms.isEmpty {
                                    WordFormsTimelineView(
                                        forms: wordForms,
                                        onSpeakForm: { formText in
                                            _ = audioService.speak(text: formText, accent: selectedAccent, kind: .phrase)
                                        }
                                    )
                                }

                                if let comparisonText = combinedComparisonText(wordNote: word.effectiveUsageComparisonNote, guide: pdfGuide) {
                                    comparisonSection(
                                        title: pdfGuide?.sectionOverview.keyDistinctionTitle ?? "So sánh nhanh",
                                        note: comparisonText
                                    )
                                }
                            }
                            .padding(.top, 12)
                        }
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .padding(14)
                        .background(QuizPalette.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(QuizPalette.cardBorder, lineWidth: 1.1)
                        )
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
        }
        .background(QuizPalette.canvasBackground.ignoresSafeArea())
        // 10. Hành động "Tiếp tục" và "Tôi biết từ này rồi"
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    AudioService.shared.playUISound(.stepAdvance)
                    onContinue()
                } label: {
                    HStack(spacing: 8) {
                        Text("Tiếp tục")
                            .font(AppTypography.primaryButton)
                        ScrollingoInlineIcon("arrow.right", size: 16, color: .white)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Capsule())
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Color(hex: 0x18B852),
                        depthColor: Color(hex: 0x118D3D),
                        cornerRadius: 26,
                        depthHeight: 3
                    )
                )
                .accessibilityIdentifier("familiarization_continue_button")

                if let onAlreadyKnow {
                    Button {
                        AudioService.shared.playUISound(.uiSelect)
                        onAlreadyKnow()
                    } label: {
                        HStack(spacing: 7) {
                            ScrollingoInlineIcon("checkmark", size: 15, color: Color(hex: 0x16A34A))
                            Text("Tôi biết từ này rồi")
                                .font(AppTypography.secondaryButton)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(Color(hex: 0x16A34A))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.Colors.surface)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Color(hex: 0x16A34A).opacity(0.75), lineWidth: 1.4)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("familiarization_already_know_button")
                }
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .background(
                QuizPalette.canvasBackground
                    .ignoresSafeArea(edges: .bottom)
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(QuizPalette.cardBorder.opacity(0.65))
                    .frame(height: 1)
            }
        }
        .task(id: word.id) {
            showMoreDetails = false
            audioStatusBanner = nil
            guard autoSpeakNewWord else { return }
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            let primaryEx = word.displayExampleItems(
                contextualSentence: contextualExample.sentence,
                contextualTranslation: contextualExample.translation
            ).first?.sentence
            let pron = word.lexicalPronunciationDescriptor(exampleSentence: primaryEx)
            autoSpeakPreferredIfAvailable(pronDesc: pron)
        }
    }

    // MARK: - Header ("Học từ mới" + Progress)

    private var familiarizationHeader: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    onClose()
                } label: {
                    ScrollingoInlineIcon("xmark", size: 15, color: QuizPalette.secondaryInk)
                        .frame(width: 40, height: 40)
                        .background(QuizPalette.cardSurface)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(QuizPalette.cardBorder, lineWidth: 1)
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đóng")

                HStack(spacing: 8) {
                    ScrollingoMascotView(width: 28, mood: .curious, interactive: false)
                    Text("Học từ mới")
                        .font(AppTypography.screenTitle)
                        .foregroundStyle(QuizPalette.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                Text("\(min(currentStep + 1, max(1, totalSteps)))/\(max(1, totalSteps))")
                    .font(AppTypography.metadataLabel.monospacedDigit())
                    .foregroundStyle(QuizPalette.primaryInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(QuizPalette.mutedSurface)
                    .clipShape(Capsule())
            }

            GlossyProgressBar(
                progress: progressRatio,
                fillColor: Color(hex: 0x18B852),
                trackColor: QuizPalette.mutedSurface,
                height: 10
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tiến độ học từ mới \(min(currentStep + 1, max(1, totalSteps))) trên \(max(1, totalSteps))")
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .padding(.vertical, Theme.Spacing.small)
    }

    // MARK: - 1. Target Word / Phrase (§3: Montserrat Semibold 32 pt)

    private func targetWordSection(pronDesc: PronunciationDescriptor) -> some View {
        let canSpeakSelected = (selectedAccent == .us ? pronDesc.isUSVerified : pronDesc.isUKVerified)
            && AudioService.isStrictVariantVoiceAvailable(selectedAccent)
        let speakBtn = Button {
            speakTargetWordStrict(accent: selectedAccent, pronDesc: pronDesc)
        } label: {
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

        return HStack(alignment: .center, spacing: 14) {
            #if canImport(UIKit)
            if VocabularyIllustrationService.shared.hasDisplayableIllustration(for: word) {
                WordInteractiveIllustrationTile(
                    word: word,
                    size: 72,
                    onTapPronounce: {
                        let pron = word.lexicalPronunciationDescriptor()
                        autoSpeakPreferredIfAvailable(pronDesc: pron)
                    }
                )
            }
            #endif

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(word.word)
                        .font(AppTypography.studyCardPrimaryWord)
                        .foregroundStyle(Color(hex: 0x0284C7))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if canSpeakSelected {
                        speakBtn
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(word.word)
                        .font(AppTypography.studyCardPrimaryWord)
                        .foregroundStyle(Color(hex: 0x0284C7))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if canSpeakSelected {
                        speakBtn
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Từ đang học: \(word.word)")
        }
    }

    // MARK: - 3. "Từ loại" (Full Vietnamese + Verified Grammatical Traits)

    private func partOfSpeechSection(posDesc: PartOfSpeechDescriptor) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Từ loại")
                .font(AppTypography.metadataLabel)
                .foregroundStyle(QuizPalette.secondaryInk)

            if posDesc.isVerified {
                FlowLayoutSpacing(spacing: 8) {
                    Text(posDesc.displayLabel)
                        .font(AppTypography.partOfSpeech)
                        .foregroundStyle(Color(hex: 0x0369A1))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0xE0F2FE))
                        .clipShape(Capsule())
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(posDesc.verifiedGrammaticalTraits, id: \.self) { trait in
                        Text(trait)
                            .font(AppTypography.partOfSpeech)
                            .foregroundStyle(QuizPalette.primaryInk)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(QuizPalette.mutedSurface)
                            .clipShape(Capsule())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Từ loại: \(posDesc.displayLineWithTraits)")
            } else {
                Text(PartOfSpeechDescriptor.missingPlaceholder)
                    .font(AppTypography.partOfSpeech)
                    .foregroundStyle(QuizPalette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Từ loại: \(PartOfSpeechDescriptor.missingPlaceholder)")
            }
        }
        .accessibilityIdentifier("familiarization_pos_section")
    }

    // MARK: - 2. "Phiên âm" (Anh–Mỹ (US) & Anh–Anh (UK) + Audio)

    private func pronunciationSection(pronDesc: PronunciationDescriptor) -> some View {
        let usVoiceAvailable = AudioService.isStrictVariantVoiceAvailable(.us)
        let ukVoiceAvailable = AudioService.isStrictVariantVoiceAvailable(.uk)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Phiên âm")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(QuizPalette.secondaryInk)
                Spacer()
                PlaybackSpeedSelectorBar(
                    selectedSpeed: speedBinding,
                    audioService: audioService,
                    showHeaderSummary: false
                )
            }

            VStack(spacing: 10) {
                pronunciationVariantRow(
                    variantTitle: "Anh–Mỹ (US)",
                    ipa: pronDesc.usFamiliarIPA ?? pronDesc.usIPA,
                    readingGuide: pronDesc.usReadingGuide,
                    soundTips: pronDesc.vietnameseSoundTips(for: .us),
                    isVerified: pronDesc.isUSVerified,
                    missingMessage: PronunciationDescriptor.missingUSPlaceholder,
                    isVoiceAvailable: usVoiceAvailable && pronDesc.isUSVerified,
                    voiceUnavailableMessage: usVoiceAvailable
                        ? "Chưa có phát âm đã xác minh"
                        : "Chưa có âm thanh Anh–Mỹ (US)",
                    voiceOverVariantName: "Anh–Mỹ",
                    accent: .us,
                    pronDesc: pronDesc
                )

                Rectangle()
                    .fill(QuizPalette.cardBorder.opacity(0.45))
                    .frame(height: 1)

                pronunciationVariantRow(
                    variantTitle: "Anh–Anh (UK)",
                    ipa: pronDesc.ukFamiliarIPA ?? pronDesc.ukIPA,
                    readingGuide: pronDesc.ukReadingGuide,
                    soundTips: pronDesc.vietnameseSoundTips(for: .uk),
                    isVerified: pronDesc.isUKVerified,
                    missingMessage: PronunciationDescriptor.missingUKPlaceholder,
                    isVoiceAvailable: ukVoiceAvailable && pronDesc.isUKVerified,
                    voiceUnavailableMessage: ukVoiceAvailable
                        ? "Chưa có phát âm đã xác minh"
                        : "Chưa có âm thanh Anh–Anh (UK)",
                    voiceOverVariantName: "Anh–Anh",
                    accent: .uk,
                    pronDesc: pronDesc
                )
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuizPalette.mutedSurface.opacity(0.62))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            if pronDesc.areBothVerifiedAndIdentical {
                Text("Cả hai biến thể Anh–Mỹ và Anh–Anh đều có cùng phiên âm này theo nguồn đã xác minh.")
                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                    .foregroundStyle(QuizPalette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let inflected = pronDesc.inflectedFormInfo {
                HStack(alignment: .top, spacing: 6) {
                    ScrollingoInlineIcon("info.circle.fill", size: 14, color: Theme.Colors.prepBlue)
                        .padding(.top, 2)
                    Text(inflected.explanationNote)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(QuizPalette.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.Colors.prepBlueTint.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if let audioStatusBanner {
                Text(audioStatusBanner)
                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                    .foregroundStyle(Theme.Colors.softRedError)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("familiarization_ipa_section")
    }

    private func pronunciationVariantRow(
        variantTitle: String,
        ipa: String?,
        readingGuide: String?,
        soundTips: [String],
        isVerified: Bool,
        missingMessage: String,
        isVoiceAvailable: Bool,
        voiceUnavailableMessage: String,
        voiceOverVariantName: String,
        accent: PronunciationAccent,
        pronDesc: PronunciationDescriptor
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                pronunciationVariantLabelAndIPA(
                    variantTitle: variantTitle,
                    ipa: ipa,
                    readingGuide: readingGuide,
                    soundTips: soundTips,
                    isVerified: isVerified,
                    missingMessage: missingMessage,
                    voiceOverVariantName: voiceOverVariantName
                )
                pronunciationVariantActionButton(
                    isVoiceAvailable: isVoiceAvailable,
                    voiceUnavailableMessage: voiceUnavailableMessage,
                    voiceOverVariantName: voiceOverVariantName,
                    accent: accent,
                    pronDesc: pronDesc
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                pronunciationVariantLabelAndIPA(
                    variantTitle: variantTitle,
                    ipa: ipa,
                    readingGuide: readingGuide,
                    soundTips: soundTips,
                    isVerified: isVerified,
                    missingMessage: missingMessage,
                    voiceOverVariantName: voiceOverVariantName
                )
                pronunciationVariantActionButton(
                    isVoiceAvailable: isVoiceAvailable,
                    voiceUnavailableMessage: voiceUnavailableMessage,
                    voiceOverVariantName: voiceOverVariantName,
                    accent: accent,
                    pronDesc: pronDesc
                )
            }
        }
    }

    private func pronunciationVariantLabelAndIPA(
        variantTitle: String,
        ipa: String?,
        readingGuide: String?,
        soundTips: [String],
        isVerified: Bool,
        missingMessage: String,
        voiceOverVariantName: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(variantTitle)
                .font(AppTypography.metadataLabel)
                .foregroundStyle(Theme.Colors.prepBlue)

            if isVerified, let ipa, !ipa.isEmpty {
                // Toàn bộ chuỗi IPA dùng đồng nhất Noto Sans Regular 18 pt (§3 & §7) để hiển thị chuẩn mọi ký hiệu và dấu kết hợp.
                Text(ipa)
                    .font(AppTypography.ipaText)
                    .foregroundStyle(QuizPalette.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityLabel("Phiên âm \(voiceOverVariantName): \(ipa)")

                if let readingGuide, !readingGuide.isEmpty {
                    Text("Đọc quen mắt: \(readingGuide)")
                        .font(AppTypography.custom(.notoSansMedium, size: 13.5, relativeTo: .footnote))
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ForEach(soundTips, id: \.self) { tip in
                    Text(tip)
                        .font(AppTypography.custom(.notoSansRegular, size: 12.5, relativeTo: .caption))
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(missingMessage)
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(QuizPalette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(missingMessage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func pronunciationVariantActionButton(
        isVoiceAvailable: Bool,
        voiceUnavailableMessage: String,
        voiceOverVariantName: String,
        accent: PronunciationAccent,
        pronDesc: PronunciationDescriptor
    ) -> some View {
        if isVoiceAvailable {
            Button {
                speakTargetWordStrict(accent: accent, pronDesc: pronDesc)
            } label: {
                HStack(spacing: 6) {
                    ScrollingoSpeakerIcon(
                        isSpeaking: false,
                        size: 15,
                        primaryColor: Theme.Colors.prepBlue
                    )
                    Text("Nghe phát âm")
                        .font(AppTypography.metadataLabel)
                }
                .foregroundStyle(Theme.Colors.prepBlue)
                .padding(.horizontal, 12)
                .frame(minHeight: 38)
                .background(Theme.Colors.prepBlueTint)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nghe phát âm \(voiceOverVariantName) cho từ \(word.word)")
            .accessibilityIdentifier("familiarization_speak_\(accent.rawValue)_button")
        } else {
            Text(voiceUnavailableMessage)
                .font(AppTypography.settingsDescription)
                .foregroundStyle(QuizPalette.secondaryInk)
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(QuizPalette.cardSurface.opacity(0.85))
                .clipShape(Capsule())
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Secondary Metadata Row (CEFR + Bậc ghi nhớ)

    private var secondaryMetadataRow: some View {
        FlowLayoutSpacing(spacing: 8) {
            if let cefr = word.parsedCEFRLevel?.code {
                HStack(spacing: 5) {
                    ScrollingoInlineIcon("graduationcap.fill", size: 13, color: Theme.Colors.prepBlue, accentColor: Theme.Colors.champagneGold)
                    Text("Trình độ \(cefr)")
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(Theme.Colors.prepBlue)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.Colors.prepBlueTint)
                .clipShape(Capsule())
            }

            HStack(spacing: 6) {
                MemoryLevelBadgeView(level: word.memoryLevel, size: 16)
                Text("Bậc ghi nhớ: \(word.memoryLevel.fullVietnameseTitle)")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(QuizPalette.secondaryInk)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(QuizPalette.mutedSurface)
            .clipShape(Capsule())
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - 4. Nghĩa tiếng Việt chính & 5. Cách dùng / Giải thích

    private var meaningSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Nghĩa tiếng Việt")
                .font(AppTypography.metadataLabel)
                .foregroundStyle(QuizPalette.secondaryInk)

            Text(word.vietnameseMeaning)
                .font(AppTypography.primaryMeaning)
                .foregroundStyle(QuizPalette.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Nghĩa tiếng Việt: \(word.vietnameseMeaning)")
        }
    }

    @ViewBuilder
    private func usageExplanationSection(pdfGuide: HuyForumPDFWorkbookCatalog.WordContextualPDFGuide?) -> some View {
        let note = word.detailedVietnameseExplanation.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasNote = !note.isEmpty && note.caseInsensitiveCompare(word.vietnameseMeaning) != .orderedSame
        let pattern = word.effectiveUsagePattern?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let guideDetail = pdfGuide?.sectionOverview.keyDistinctionDetail.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if hasNote || !pattern.isEmpty || !guideDetail.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Cách dùng & sắc thái nghĩa")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(QuizPalette.secondaryInk)

                if hasNote {
                    Text(note)
                        .font(AppTypography.usageExplanation)
                        .foregroundStyle(QuizPalette.primaryInk)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !pattern.isEmpty {
                    Text(pattern)
                        .font(AppTypography.usageExplanation)
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !guideDetail.isEmpty {
                    Text(guideDetail)
                        .font(AppTypography.usageExplanation)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 6 & 7. Câu ví dụ tiếng Anh & Bản dịch câu ví dụ

    private func primaryExampleAndTranslationSection(
        _ primaryExample: WordExampleCardItem,
        pronDesc: PronunciationDescriptor
    ) -> some View {
        let canSpeakSentence = AudioService.isStrictVariantVoiceAvailable(selectedAccent)
            || AudioService.resolveVoice(for: selectedAccent) != nil
        return VStack(alignment: .leading, spacing: AppTypography.paragraphSpacing) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center) {
                    Text("Câu ví dụ")
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(QuizPalette.secondaryInk)
                    Spacer()
                    if canSpeakSentence {
                        Button {
                            _ = audioService.speak(
                                text: primaryExample.sentence,
                                accent: selectedAccent,
                                kind: .sentence,
                                speechRateMultiplier: selectedSpeed.rawValue
                            )
                        } label: {
                            HStack(spacing: 5) {
                                ScrollingoSpeakerIcon(
                                    isSpeaking: false,
                                    size: 14,
                                    primaryColor: Theme.Colors.prepBlue
                                )
                                Text("Nghe câu")
                                    .font(AppTypography.metadataLabel)
                            }
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Theme.Colors.prepBlueTint)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Nghe câu ví dụ tiếng Anh")
                    }
                }

                highlightedAnswerSentenceText(
                    sentence: primaryExample.sentence,
                    answer: pronDesc.inflectedFormInfo?.surfaceFormInExample ?? word.word,
                    highlightColor: Theme.Colors.prepBlue
                )
                .foregroundStyle(QuizPalette.primaryInk)
                .lineSpacing(AppTypography.readingLineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Câu ví dụ tiếng Anh: \(primaryExample.sentence)")
            }

            if !primaryExample.translation.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bản dịch")
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(QuizPalette.secondaryInk)

                    Text(primaryExample.translation)
                        .font(AppTypography.exampleTranslation)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .lineSpacing(AppTypography.readingLineSpacing)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Bản dịch tiếng Việt: \(primaryExample.translation)")
                }
            }

            if canSpeakSentence {
                SeekableAudioPlayerControlCard(
                    listeningTitle: "",
                    transcriptText: primaryExample.sentence,
                    translationText: nil,
                    allowsTranscriptDisplay: false,
                    accent: selectedAccent,
                    playbackSpeed: speedBinding,
                    audioService: audioService,
                    onTogglePlayPause: {
                        _ = audioService.toggleSeekablePlayPause(
                            text: primaryExample.sentence,
                            accent: selectedAccent,
                            kind: .sentence,
                            rateMultiplier: selectedSpeed.rawValue
                        )
                    },
                    onSeekProgress: { progress in
                        audioService.configurePreviewMetadata(for: primaryExample.sentence, rateMultiplier: selectedSpeed.rawValue)
                        audioService.seekActivePlayback(toProgress: progress)
                    }
                )
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QuizPalette.mutedSurface.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Cụm từ thường gặp & Các cách dùng khác đã xác minh

    private func collocationsAndUsageSection(
        pdfGuide: HuyForumPDFWorkbookCatalog.WordContextualPDFGuide?
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !word.collocations.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Cụm từ thường gặp")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(QuizPalette.primaryInk)

                    FlowLayoutSpacing(spacing: 8) {
                        ForEach(word.collocations, id: \.self) { coll in
                            Text(coll)
                                .font(AppTypography.relatedPhrase)
                                .foregroundStyle(Theme.Colors.prepBlue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Theme.Colors.prepBlueTint)
                                .clipShape(Capsule())
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            if let pattern = word.effectiveUsagePattern?.trimmingCharacters(in: .whitespacesAndNewlines),
               !pattern.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Cấu trúc sử dụng")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(QuizPalette.primaryInk)
                    Text(pattern)
                        .font(AppTypography.relatedPhrase)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if let overview = pdfGuide?.sectionOverview.keyDistinctionDetail, !overview.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lưu ý dùng từ")
                        .font(AppTypography.relatedPhraseGroupTitle)
                        .foregroundStyle(QuizPalette.primaryInk)
                    Text(overview)
                        .font(AppTypography.relatedPhrase)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QuizPalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(QuizPalette.cardBorder, lineWidth: 1.1)
        )
    }

    private func otherVerifiedSensesSection(_ senses: [VerifiedAlternativeSenseItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Các cách dùng khác đã xác minh")
                .font(AppTypography.relatedPhraseGroupTitle)
                .foregroundStyle(QuizPalette.primaryInk)

            ForEach(senses) { sense in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(sense.partOfSpeechLabel)
                            .font(AppTypography.partOfSpeech)
                            .foregroundStyle(Color(hex: 0x0369A1))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color(hex: 0xE0F2FE))
                            .clipShape(Capsule())

                        Text(sense.vietnameseMeaning)
                            .font(AppTypography.primaryMeaning)
                            .foregroundStyle(QuizPalette.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if sense.usIPA != nil || sense.ukIPA != nil {
                        HStack(spacing: 10) {
                            if let usIPA = sense.usIPA {
                                Text("US \(usIPA)")
                                    .font(AppTypography.ipaText)
                                    .foregroundStyle(QuizPalette.secondaryInk)
                            }
                            if let ukIPA = sense.ukIPA {
                                Text("UK \(ukIPA)")
                                    .font(AppTypography.ipaText)
                                    .foregroundStyle(QuizPalette.secondaryInk)
                            }
                        }
                    }

                    if !sense.exampleSentence.isEmpty {
                        Text(sense.exampleSentence)
                            .font(AppTypography.exampleSentence)
                            .foregroundStyle(QuizPalette.primaryInk)
                            .lineSpacing(AppTypography.readingLineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !sense.exampleTranslation.isEmpty {
                        Text(sense.exampleTranslation)
                            .font(AppTypography.exampleTranslation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .lineSpacing(AppTypography.readingLineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuizPalette.mutedSurface.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QuizPalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(QuizPalette.cardBorder, lineWidth: 1.1)
        )
    }

    private func combinedComparisonText(wordNote: String?, guide: HuyForumPDFWorkbookCatalog.WordContextualPDFGuide?) -> String? {
        let base = wordNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let guideDetail = guide?.sectionOverview.keyDistinctionDetail.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if base.isEmpty && guideDetail.isEmpty { return nil }
        if base.isEmpty { return guideDetail }
        if guideDetail.isEmpty || base.localizedCaseInsensitiveContains(guideDetail) { return base }
        return base
    }

    private func comparisonSection(title: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ScrollingoInlineIcon("arrow.left.arrow.right", size: 13, color: Theme.Colors.streakOrangeDepth)
                Text(title)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.streakOrangeDepth)
            }

            Text(note)
                .font(AppTypography.relatedPhrase)
                .foregroundStyle(QuizPalette.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.medium)
        .background(Theme.Colors.streakOrangeTint)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.streakOrange.opacity(0.35), lineWidth: 1.5)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Bố cục xuống dòng tự động nhẹ nhàng cho badge Từ loại, đặc điểm ngữ pháp, collocations (hỗ trợ Dynamic Type & 375pt).
struct FlowLayoutSpacing: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            usedWidth = max(usedWidth, currentX + size.width)
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? usedWidth, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
