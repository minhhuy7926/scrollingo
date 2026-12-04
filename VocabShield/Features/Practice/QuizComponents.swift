import SwiftUI
import SwiftData

/// Typealias chuẩn cho màn hình thử thách từ vựng mở từ Shield (V13.0 §4)
public typealias VocabularyChallengeView = QuizView

/// Dữ liệu một câu hỏi kiểm tra độc lập và bất biến trong phiên Quiz
public struct QuizQuestion: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let wordId: UUID
    public let targetWord: String
    public let vietnameseMeaning: String
    public let ipa: String
    public let partOfSpeech: String
    public let exampleSentence: String
    public let exampleTranslation: String
    public var userAnswer: String
    public var result: ReviewResultType?
    public var isSubmitted: Bool

    public init(from word: VocabularyWord) {
        self.id = word.id
        self.wordId = word.id
        self.targetWord = word.word
        self.vietnameseMeaning = word.vietnameseMeaning
        self.ipa = word.ipa
        self.partOfSpeech = word.partOfSpeech
        self.exampleSentence = word.exampleSentence
        self.exampleTranslation = word.exampleTranslation
        self.userAnswer = ""
        self.result = nil
        self.isSubmitted = false
    }
}

/// Máy trạng thái rõ ràng cho phiên Quiz (§4 V12.0)
/// Quy tắc: answering → checking → correct / incorrect / skipped → next question (answering)
/// Sau câu cuối: correct / incorrect / skipped → completed → unlock
public enum QuizSessionState: Equatable, Sendable {
    case loading
    case answering
    case checking
    case correct
    case incorrect
    case skipped
    case completed
    case error(String)

    public var isShowingFeedback: Bool {
        switch self {
        case .correct, .incorrect, .skipped:
            return true
        default:
            return false
        }
    }

    public var canSubmitAnswer: Bool {
        self == .answering
    }
}

// MARK: - V29.0 Quiz Design System & Reusable UI Components

/// Bảng màu thống nhất cho Quiz V33.0 (PrepVocab × Duolingo — Tươi sáng, Tương phản cao, Nút 3D).
/// Alabaster #F4F7FB · Prep Cobalt #1D6BFF · Duolingo Green #58CC02 · Coral #FF4B4B.
enum QuizPalette {
    static var canvasBackground: Color { Theme.Colors.background }
    static var cardSurface: Color { Theme.Colors.surface }
    static var mutedSurface: Color { Theme.Colors.adaptiveTrack }
    static var cardBorder: Color { Theme.Colors.cardBorder }
    static var primaryInk: Color { Theme.Colors.adaptivePrimaryText }
    static var secondaryInk: Color { Theme.Colors.adaptiveSecondaryText }

    static let midnightIndigo = Theme.Colors.prepBlue
    static let accentIndigo = Theme.Colors.prepBlue
    static let champagneGold = Theme.Colors.learningGreen
    static let ivoryText = Color.white

    static var correctFill: Color { Theme.Colors.learningGreenTint }
    static var correctInk: Color { Theme.Colors.learningGreenDepth }
    static var wrongFill: Color { Theme.Colors.coralRedTint }
    static var wrongInk: Color { Theme.Colors.coralRed }
}

public enum QuizOptionVisualState: Equatable, Sendable {
    case neutral
    case selected
    case correct
    case incorrect
}

public enum QuizSpeakingUIState: Equatable, Sendable {
    case idle
    case listening
    case processing
    case result

    public var statusTitle: String {
        switch self {
        case .idle: return "Nhấn micro để nói"
        case .listening: return "Đang nghe..."
        case .processing: return "Đang xử lý..."
        case .result: return "Đã nhận diện"
        }
    }
}

/// Header tối giản + thanh tiến độ Champagne Gold bo tròn (V29.0 §4.1 & §4.2)
struct QuizHeaderAndProgressView: View {
    let stageTitle: String
    let currentStep: Int
    let totalSteps: Int
    let progressRatio: Double
    let emergencyTitle: String?
    let onEmergencyTap: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    AudioService.shared.playUISound(.uiTap)
                    onClose()
                } label: {
                    ScrollingoInlineIcon("xmark", size: 15, color: QuizPalette.primaryInk)
                        .frame(width: 40, height: 40)
                        .background(QuizPalette.cardSurface)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(QuizPalette.cardBorder, lineWidth: 1)
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Đóng bài học")

                Text(stageTitle)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(QuizPalette.primaryInk)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)

                if let emergencyTitle, let onEmergencyTap {
                    Button(action: onEmergencyTap) {
                        Text(emergencyTitle)
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(QuizPalette.wrongInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(QuizPalette.wrongFill)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Thoát khẩn cấp mở khóa 15 phút")
                }

                Text("\(min(max(1, currentStep), max(1, totalSteps)))/\(max(1, totalSteps))")
                    .font(AppTypography.metadataLabel.monospacedDigit())
                    .foregroundStyle(QuizPalette.secondaryInk)
                    .frame(minWidth: 38, alignment: .trailing)
                    .accessibilityLabel("Câu \(min(max(1, currentStep), max(1, totalSteps))) trên \(max(1, totalSteps))")
            }

            GlossyProgressBar(
                progress: progressRatio,
                fillColor: Theme.Colors.learningGreen,
                trackColor: QuizPalette.mutedSurface,
                height: 14
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tiến độ bài học \(Int((max(0, min(1, progressRatio)) * 100).rounded())) phần trăm")
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}

/// Khối hiển thị câu hỏi trung tâm, rõ ràng, ít chữ thừa (V29.0 §4.3)
struct QuizQuestionPromptCard: View {
    let promptText: String
    let mainDisplayText: String
    let ipaText: String?
    let partOfSpeech: String
    let showSpeakButton: Bool
    let illustrationWord: VocabularyWord?
    var hideTargetAndIPAForAccessibility: Bool = false
    let onSpeak: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var wordFontSize: CGFloat = 32

    var body: some View {
        VStack(spacing: 14) {
            if let wordObj = illustrationWord {
                #if canImport(UIKit)
                if VocabularyIllustrationService.shared.hasDisplayableIllustration(for: wordObj) {
                    VocabularyIllustrationCardView(
                        word: wordObj,
                        height: 96,
                        showFallbackBadge: false,
                        onTap: showSpeakButton ? onSpeak : nil
                    )
                }
                #endif
            }

            Text(promptText)
                .font(AppTypography.exerciseQuestionPrompt)
                .foregroundStyle(QuizPalette.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            let isLongContextualPrompt = mainDisplayText.count > 42 || mainDisplayText.contains("\n")
            Text(mainDisplayText)
                .font(isLongContextualPrompt ? AppTypography.listeningTranscript : AppTypography.studyCardPrimaryWord)
                .foregroundStyle(QuizPalette.primaryInk)
                .multilineTextAlignment(isLongContextualPrompt ? .leading : .center)
                .lineSpacing(isLongContextualPrompt ? AppTypography.readingLineSpacing : 2)
                .fixedSize(horizontal: false, vertical: true)

            FlowLayoutSpacing(spacing: 10) {
                if !hideTargetAndIPAForAccessibility, let rawIPA = ipaText {
                    let cleanIPA = IPAFormatter.preserveSourceIPA(rawIPA, includeSlashes: true)
                    if !cleanIPA.isEmpty {
                        Text(cleanIPA)
                            .font(AppTypography.ipaText)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if showSpeakButton {
                    Button(action: onSpeak) {
                        ScrollingoSpeakerIcon(
                            isSpeaking: false,
                            size: 20,
                            primaryColor: Theme.Colors.prepBlue
                        )
                        .frame(width: 42, height: 42)
                        .contentShape(Circle())
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.prepBlueTint,
                            depthColor: Theme.Colors.prepBlue.opacity(0.28),
                            borderColor: Theme.Colors.prepBlue.opacity(0.32),
                            cornerRadius: 21,
                            depthHeight: 2.5
                        )
                    )
                    .accessibilityLabel(hideTargetAndIPAForAccessibility ? "Nghe phát âm câu hỏi" : "Nghe phát âm")
                }

                let formattedPOS = LexicalMetadataResolver.formatPartOfSpeechForDisplay(partOfSpeech)
                if !formattedPOS.isEmpty && !hideTargetAndIPAForAccessibility {
                    Text(formattedPOS)
                        .font(AppTypography.partOfSpeech)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(QuizPalette.mutedSurface)
                        .clipShape(Capsule())
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }
}

/// Thẻ đáp án trắc nghiệm ngang A / B / C / D chuẩn Duolingo nổi 3D 4 trạng thái
struct QuizMultipleChoiceOptionRow: View {
    let letter: String
    let text: String
    let state: QuizOptionVisualState
    let isInteractive: Bool
    let action: () -> Void

    private var borderColor: Color {
        switch state {
        case .neutral: return QuizPalette.cardBorder
        case .selected: return Theme.Colors.prepBlue
        case .correct: return Theme.Colors.learningGreen
        case .incorrect: return Theme.Colors.coralRed
        }
    }

    private var depthColor: Color {
        switch state {
        case .neutral: return Theme.Colors.tactileBorderBottom
        case .selected: return Theme.Colors.prepBlueDepth
        case .correct: return Theme.Colors.learningGreenDepth
        case .incorrect: return Theme.Colors.coralRedDepth
        }
    }

    private var fillColor: Color {
        switch state {
        case .neutral: return QuizPalette.cardSurface
        case .selected: return Theme.Colors.prepBlueTint
        case .correct: return QuizPalette.correctFill
        case .incorrect: return QuizPalette.wrongFill
        }
    }

    private var badgeFillColor: Color {
        switch state {
        case .neutral: return QuizPalette.mutedSurface
        case .selected: return Theme.Colors.prepBlue
        case .correct: return Theme.Colors.learningGreen
        case .incorrect: return Theme.Colors.coralRed
        }
    }

    private var badgeTextColor: Color {
        switch state {
        case .neutral: return QuizPalette.primaryInk
        case .selected, .correct, .incorrect: return .white
        }
    }

    var body: some View {
        Button {
            AudioService.shared.playUISound(.uiSelect)
            action()
        } label: {
            HStack(spacing: 14) {
                Text(letter)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(badgeTextColor)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(badgeFillColor)
                    )

                Text(text)
                    .font(AppTypography.exerciseAnswerOption)
                    .foregroundStyle(QuizPalette.primaryInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                switch state {
                case .neutral:
                    EmptyView()
                case .selected:
                    ScrollingoInlineIcon("checkmark.circle.fill", size: 20, color: Theme.Colors.prepBlue)
                case .correct:
                    ScrollingoInlineIcon("checkmark.circle.fill", size: 20, color: Theme.Colors.learningGreenDepth)
                case .incorrect:
                    ScrollingoInlineIcon("xmark.circle.fill", size: 20, color: Theme.Colors.coralRed)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(
            Tactile3DButtonStyle(
                fillColor: fillColor,
                depthColor: depthColor,
                borderColor: borderColor,
                cornerRadius: 16,
                depthHeight: 3
            )
        )
        .disabled(!isInteractive)
        .accessibilityLabel("Đáp án \(letter): \(text)")
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
        .accessibilityValue(state == .correct ? "Đúng" : (state == .incorrect ? "Sai" : ""))
    }
}

/// Ô nhập Writing bo tròn rõ ràng, hỗ trợ submit từ bàn phím (V29.0 §6)
struct QuizWritingInputBox: View {
    @Binding var text: String
    var focusBinding: FocusState<Bool>.Binding
    let isEditable: Bool
    let feedbackState: QuizOptionVisualState
    let accessibilityID: String
    let onSubmit: () -> Void

    private var strokeColor: Color {
        switch feedbackState {
        case .correct: return QuizPalette.correctInk
        case .incorrect: return QuizPalette.wrongInk
        case .selected, .neutral:
            if focusBinding.wrappedValue || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return QuizPalette.accentIndigo
            }
            return QuizPalette.cardBorder
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            TextField("Nhập câu trả lời...", text: $text)
                .font(AppTypography.textInputAndSearch)
                .foregroundStyle(QuizPalette.primaryInk)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .focused(focusBinding)
                .disabled(!isEditable)
                .onSubmit(onSubmit)
                .accessibilityIdentifier(accessibilityID)

            if !text.isEmpty && isEditable {
                Button {
                    text = ""
                } label: {
                    ScrollingoInlineIcon("xmark.circle.fill", size: 18, color: QuizPalette.secondaryInk)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Xóa nội dung đã nhập")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(QuizPalette.cardSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(strokeColor, lineWidth: feedbackState == .neutral ? 1.5 : 2)
        )
    }
}

/// Nút hành động chính 3D nổi chuẩn Duolingo ở đáy Quiz (Kiểm tra / Hoàn tất...)
struct QuizPrimaryActionButton: View {
    let title: String
    let isEnabled: Bool
    var fillColor: Color = Theme.Colors.prepBlue
    var soundEffect: SoundEffectType? = nil
    let action: () -> Void

    private var resolvedFill: Color {
        isEnabled ? fillColor : QuizPalette.mutedSurface
    }

    private var resolvedDepth: Color {
        guard isEnabled else { return QuizPalette.cardBorder }
        if fillColor == Theme.Colors.learningGreen || fillColor == QuizPalette.correctInk {
            return Theme.Colors.learningGreenDepth
        }
        if fillColor == Theme.Colors.coralRed || fillColor == QuizPalette.wrongInk {
            return Theme.Colors.coralRedDepth
        }
        return Theme.Colors.prepBlueDepth
    }

    var body: some View {
        Button {
            if let soundEffect {
                AudioService.shared.playUISound(soundEffect)
            }
            action()
        } label: {
            Text(title)
                .font(AppTypography.primaryButton)
                .foregroundStyle(isEnabled ? Color.white : QuizPalette.secondaryInk)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 50)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(
            Tactile3DButtonStyle(
                fillColor: resolvedFill,
                depthColor: resolvedDepth,
                cornerRadius: 16,
                depthHeight: 4
            )
        )
        .disabled(!isEnabled)
    }
}

/// Tô sáng đáp án hoặc từ mục tiêu trong câu ví dụ tĩnh dùng `Noto Sans Semibold` ở cùng cỡ chữ (`18 pt`, §3 & §4).
func highlightedAnswerSentenceText(
    sentence: String,
    answer: String,
    highlightColor: Color
) -> Text {
    let trimmedAnswer = answer.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedAnswer.isEmpty else {
        return Text(sentence).font(AppTypography.exampleSentence)
    }

    let pattern = "(?i)(?<![A-Za-z0-9])" + NSRegularExpression.escapedPattern(for: trimmedAnswer) + "(?![A-Za-z0-9])"
    if let regex = try? NSRegularExpression(pattern: pattern),
       let match = regex.firstMatch(in: sentence, range: NSRange(sentence.startIndex..., in: sentence)),
       let swiftRange = Range(match.range, in: sentence) {
        let prefix = String(sentence[..<swiftRange.lowerBound])
        let matched = String(sentence[swiftRange])
        let suffix = String(sentence[swiftRange.upperBound...])
        return Text(prefix).font(AppTypography.exampleSentence)
            + Text(matched).font(AppTypography.exampleTargetWordHighlight).foregroundColor(highlightColor)
            + Text(suffix).font(AppTypography.exampleSentence)
    }

    if let range = sentence.range(of: trimmedAnswer, options: .caseInsensitive) {
        let prefix = String(sentence[..<range.lowerBound])
        let matched = String(sentence[range])
        let suffix = String(sentence[range.upperBound...])
        return Text(prefix).font(AppTypography.exampleSentence)
            + Text(matched).font(AppTypography.exampleTargetWordHighlight).foregroundColor(highlightColor)
            + Text(suffix).font(AppTypography.exampleSentence)
    }

    return Text(sentence).font(AppTypography.exampleSentence)
}

/// Feedback Panel gọn ở phía dưới màn hình, không che câu hỏi (V29.0 §8 & §9)
struct QuizFeedbackBanner: View {
    let isCorrect: Bool
    let headline: String
    let correctAnswerText: String?
    let meaningSummaryText: String
    var resolvedIPA: String? = nil
    var showIPAAfterAnswer: Bool = false
    var completedSentence: String? = nil
    var completedSentenceTranslation: String? = nil
    var highlightedAnswer: String? = nil
    let continueButtonTitle: String
    let continueAccessibilityID: String?
    let onSpeak: () -> Void
    let onContinue: () -> Void

    private var accentColor: Color {
        isCorrect ? QuizPalette.correctInk : QuizPalette.wrongInk
    }

    private var surfaceFill: Color {
        isCorrect ? QuizPalette.correctFill : QuizPalette.wrongFill
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 12) {
                ScrollingoMascotView(
                    width: 46,
                    mood: isCorrect ? .cheering : .encouraging,
                    interactive: true
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(headline)
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(accentColor)
                        .fixedSize(horizontal: false, vertical: true)

                    if !isCorrect, let correctAnswerText, !correctAnswerText.isEmpty {
                        HStack(spacing: 4) {
                            Text("Đáp án:")
                                .font(AppTypography.postAnswerExplanation)
                                .foregroundStyle(QuizPalette.secondaryInk)
                            Text(correctAnswerText)
                                .font(AppTypography.primaryMeaning)
                                .foregroundStyle(QuizPalette.primaryInk)
                        }
                    }

                    if !meaningSummaryText.isEmpty {
                        Text(meaningSummaryText)
                            .font(AppTypography.postAnswerExplanation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .lineSpacing(AppTypography.readingLineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if showIPAAfterAnswer, let ipa = resolvedIPA, !ipa.isEmpty {
                        let preservedIPA = IPAFormatter.preserveSourceIPA(ipa, includeSlashes: true)
                        Text(preservedIPA.isEmpty ? ipa : preservedIPA)
                            .font(AppTypography.ipaText)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)

                Button(action: onSpeak) {
                    ScrollingoSpeakerIcon(
                        isSpeaking: false,
                        size: 20,
                        primaryColor: QuizPalette.primaryInk
                    )
                    .frame(width: 42, height: 42)
                    .background(QuizPalette.cardSurface)
                    .clipShape(Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Nghe phát âm đáp án")
            }

            if let completed = completedSentence?.trimmingCharacters(in: .whitespacesAndNewlines),
               !completed.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    highlightedAnswerSentenceText(
                        sentence: completed,
                        answer: highlightedAnswer ?? correctAnswerText ?? "",
                        highlightColor: QuizPalette.accentIndigo
                    )
                    .foregroundStyle(QuizPalette.primaryInk)
                    .lineSpacing(AppTypography.readingLineSpacing)
                    .fixedSize(horizontal: false, vertical: true)

                    if let translation = completedSentenceTranslation?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !translation.isEmpty {
                        Text(translation)
                            .font(AppTypography.exampleTranslation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .lineSpacing(AppTypography.readingLineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuizPalette.cardSurface.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier("quiz_feedback_completed_sentence")
            }

            QuizPrimaryActionButton(
                title: continueButtonTitle,
                isEnabled: true,
                fillColor: isCorrect ? Theme.Colors.learningGreen : Theme.Colors.coralRed,
                soundEffect: .stepAdvance,
                action: onContinue
            )
            .accessibilityIdentifier(continueAccessibilityID ?? "quiz_feedback_continue")
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(
            surfaceFill
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(accentColor.opacity(0.35))
                        .frame(height: 2)
                }
                .ignoresSafeArea(edges: .bottom)
        )
        .accessibilityElement(children: .contain)
    }
}

/// Màn hình tổng kết gọn nhẹ với linh vật Mèo Cam Scrollingo & số liệu thật 100% (V29.0 §10 & §11)
struct QuizCompletionSummaryView: View {
    let subtitleText: String
    let completedQuestionsCount: Int
    let correctCount: Int
    let reviewNeededCount: Int
    let studyDurationSeconds: Int
    var customStatTiles: [(value: String, label: String, tint: Color)]? = nil
    let shieldStatusContent: AnyView?
    let onFinish: () -> Void

    static func formatDuration(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let mins = clamped / 60
        let secs = clamped % 60
        if mins > 0 {
            return "\(mins)p \(String(format: "%02d", secs))s"
        }
        return "\(secs)s"
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    ScrollingoMascotView(width: 78)
                        .padding(.top, 20)

                    VStack(spacing: 8) {
                        Text("Hoàn thành!")
                            .font(AppTypography.screenTitle)
                            .foregroundStyle(QuizPalette.primaryInk)

                        Text(subtitleText)
                            .font(AppTypography.usageExplanation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .multilineTextAlignment(.center)
                    }

                    if let shieldStatusContent {
                        shieldStatusContent
                    }

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ],
                        spacing: 12
                    ) {
                        if let customStatTiles, !customStatTiles.isEmpty {
                            ForEach(Array(customStatTiles.enumerated()), id: \.offset) { _, tile in
                                summaryStatTile(
                                    value: tile.value,
                                    label: tile.label,
                                    tint: tile.tint
                                )
                            }
                        } else {
                            summaryStatTile(
                                value: "\(completedQuestionsCount)",
                                label: "Số câu đã làm",
                                tint: QuizPalette.primaryInk
                            )
                            summaryStatTile(
                                value: "\(correctCount)",
                                label: "Trả lời đúng",
                                tint: QuizPalette.correctInk
                            )
                            summaryStatTile(
                                value: "\(reviewNeededCount)",
                                label: "Cần ôn lại",
                                tint: reviewNeededCount > 0 ? Theme.Colors.amberWarning : QuizPalette.secondaryInk
                            )
                            summaryStatTile(
                                value: Self.formatDuration(studyDurationSeconds),
                                label: "Thời gian học",
                                tint: QuizPalette.accentIndigo
                            )
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.bottom, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            VStack {
                QuizPrimaryActionButton(
                    title: "Hoàn tất",
                    isEnabled: true,
                    soundEffect: .stepAdvance,
                    action: onFinish
                )
                .accessibilityIdentifier("quiz_finish_button")
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 10)
            .padding(.bottom, 14)
            .background(QuizPalette.canvasBackground.ignoresSafeArea(edges: .bottom))
        }
    }

    private func summaryStatTile(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(AppTypography.prominentMetric.monospacedDigit())
                .foregroundStyle(tint)
            Text(label)
                .font(AppTypography.prominentMetricDescription)
                .foregroundStyle(QuizPalette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 10)
        .background(QuizPalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(QuizPalette.cardBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

// MARK: - V52.0 Reusable Interactive Pronunciation Check & Phoneme Breakdown Views

public struct PronunciationAssessmentDetailCardView: View {
    public let result: PronunciationAssessmentResult
    public var embedded: Bool = false

    public init(result: PronunciationAssessmentResult, embedded: Bool = false) {
        self.result = result
        self.embedded = embedded
    }

    private var scoreTint: Color {
        if result.accuracyPercent >= PronunciationAssessmentResult.passingScorePercent {
            return Theme.Colors.learningGreenDepth
        }
        if result.accuracyPercent >= 60 {
            return Theme.Colors.streakOrangeDepth
        }
        return Theme.Colors.coralRed
    }

    private var misheardSubtitle: String? {
        let spoken = result.recognizedTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !spoken.isEmpty else { return nil }
        if spoken.lowercased() != result.targetText.lowercased() {
            return "Nghe thành \"\(spoken)\""
        }
        return nil
    }

    public var body: some View {
        let content = VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(QuizPalette.mutedSurface, lineWidth: 5.5)
                        .frame(width: 52, height: 52)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(100, result.accuracyPercent))) / 100.0)
                        .stroke(scoreTint, style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 52, height: 52)
                    Text("\(result.accuracyPercent)%")
                        .font(AppTypography.custom(.montserratSemiBold, size: 14.5, relativeTo: .subheadline, monospacedDigits: true))
                        .foregroundStyle(scoreTint)
                }
                .accessibilityLabel("Điểm phát âm \(result.accuracyPercent) phần trăm")

                VStack(alignment: .leading, spacing: 2) {
                    Text(result.gradeHeadline)
                        .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
                        .foregroundStyle(scoreTint)

                    if let misheardSubtitle {
                        Text(misheardSubtitle)
                            .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
                            .foregroundStyle(QuizPalette.secondaryInk)
                    }
                    if !result.summaryAdvice.isEmpty {
                        Text(result.summaryAdvice)
                            .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
                            .foregroundStyle(QuizPalette.secondaryInk)
                    }
                }

                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 3) {
                if !result.targetIPADisplay.isEmpty {
                    Text("Phiên âm mẫu \(result.targetIPADisplay)")
                }
                if !result.spokenIPADisplay.isEmpty && result.spokenIPADisplay != "—" {
                    Text("Phiên âm nhận diện \(result.spokenIPADisplay)")
                }
            }
            .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
            .foregroundStyle(QuizPalette.secondaryInk)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(result.wordBreakdowns) { breakdown in
                    VStack(alignment: .leading, spacing: 5) {
                        if result.wordBreakdowns.count > 1 {
                            HStack(spacing: 6) {
                                Text(breakdown.targetWord)
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                                    .foregroundStyle(QuizPalette.secondaryInk)
                                Text("\(breakdown.accuracyPercent)%")
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2, monospacedDigits: true))
                                    .foregroundStyle(breakdown.accuracyPercent >= PronunciationAssessmentResult.passingScorePercent ? Theme.Colors.learningGreenDepth : Theme.Colors.coralRed)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(breakdown.phonemes) { p in
                                    phonemeChip(p)
                                }
                            }
                            .padding(.vertical, 1)
                        }
                    }
                }
            }

            if !result.issueItems.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(result.issueItems.prefix(3)) { issue in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("/\(issue.symbol)/")
                                .font(AppTypography.custom(.notoSansMedium, size: 12.5, relativeTo: .caption))
                                .foregroundStyle(issue.quality == .approximate ? Theme.Colors.streakOrangeDepth : Theme.Colors.coralRed)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(issue.quality == .approximate ? Theme.Colors.streakOrangeTint : Theme.Colors.coralRedTint)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                            Text(issue.feedbackNote ?? "Phát âm rõ âm /\(issue.symbol)/.")
                                .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
                                .foregroundStyle(QuizPalette.primaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pronunciation_assessment_detail_card")

        if embedded {
            content
        } else {
            content
                .padding(14)
                .background(QuizPalette.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(QuizPalette.cardBorder, lineWidth: 1.2)
                )
        }
    }

    private func phonemeChip(_ item: PhonemeEvaluationItem) -> some View {
        let fg: Color
        let bg: Color
        let border: Color
        switch item.quality {
        case .correct:
            fg = Theme.Colors.learningGreenDepth
            bg = Theme.Colors.learningGreenTint
            border = Theme.Colors.learningGreen.opacity(0.35)
        case .approximate:
            fg = Theme.Colors.streakOrangeDepth
            bg = Theme.Colors.streakOrangeTint
            border = Theme.Colors.streakOrange.opacity(0.45)
        case .substituted, .missing:
            fg = Theme.Colors.coralRed
            bg = Theme.Colors.coralRedTint
            border = Theme.Colors.coralRed.opacity(0.45)
        }

        return Text(item.symbol)
            .font(AppTypography.custom(.notoSansMedium, size: 14.5, relativeTo: .subheadline))
            .foregroundStyle(fg)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(border, lineWidth: 1)
            )
            .accessibilityLabel("\(item.position.rawValue) \(item.symbol): \(item.quality.statusLabel), \(item.scorePercent) phần trăm")
    }
}

public struct InteractivePronunciationCheckCardView: View {
    public let targetWord: String
    public let vietnameseMeaning: String?
    public let targetIPA: String?
    public let ipaUK: String?
    public let ipaUS: String?
    public var showHeaderTitle: Bool = true
    public var showsContainerBackground: Bool = true
    @ObservedObject public var audioService: AudioService
    public var onEvaluated: ((PronunciationAssessmentResult) -> Void)? = nil

    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue
    @State private var assessmentResult: PronunciationAssessmentResult? = nil
    @State private var recordingStartTask: Task<Void, Never>? = nil
    @State private var activeAttemptID: UUID? = nil
    @State private var attemptContext: (word: String, accent: PronunciationAccent)?

    public init(
        targetWord: String,
        vietnameseMeaning: String? = nil,
        targetIPA: String? = nil,
        ipaUK: String? = nil,
        ipaUS: String? = nil,
        showHeaderTitle: Bool = true,
        showsContainerBackground: Bool = true,
        audioService: AudioService,
        onEvaluated: ((PronunciationAssessmentResult) -> Void)? = nil
    ) {
        self.targetWord = targetWord
        self.vietnameseMeaning = vietnameseMeaning
        self.targetIPA = targetIPA
        self.ipaUK = ipaUK
        self.ipaUS = ipaUS
        self.showHeaderTitle = showHeaderTitle
        self.showsContainerBackground = showsContainerBackground
        self.audioService = audioService
        self.onEvaluated = onEvaluated
    }

    private var selectedAccent: PronunciationAccent {
        PronunciationAccent(rawValue: preferredAccentRaw) ?? .us
    }

    private var audioKind: AudioPlaybackKind {
        targetWord.contains(" ") ? .phrase : .word
    }

    private var micPromptLabel: String {
        switch audioService.recordingState {
        case .requestingPermission:
            return "Đang xin quyền Micro..."
        case .recording:
            return "Đang nghe · Chạm để dừng"
        case .processingSpeech:
            return "Đang phân tích giọng đọc..."
        case .recordedReady:
            return assessmentResult == nil ? "Đã thu âm · Chạm để nói lại" : "Chạm để nói lại"
        case .permissionDenied, .error:
            return "Chạm Micro để thử lại"
        case .idle, .ready:
            return assessmentResult == nil ? "Chạm để nói" : "Chạm để nói lại"
        }
    }

    private var activePronunciationFailureMessage: String? {
        audioService.recordingState.failureMessage ?? audioService.speechErrorMessage
    }

    private var isWaitingForRecording: Bool {
        recordingStartTask != nil
            || audioService.recordingState == .requestingPermission
            || audioService.recordingState == .processingSpeech
    }

    public var body: some View {
        let inner = VStack(spacing: 14) {
            HStack(spacing: 8) {
                Button {
                    guard activeAttemptID == nil, !isWaitingForRecording, !audioService.isRecordingSpeech else { return }
                    _ = audioService.speak(text: targetWord, accent: selectedAccent, kind: audioKind, speechRateMultiplier: 1.0)
                } label: {
                    HStack(spacing: 5) {
                        ScrollingoSpeakerIcon(isSpeaking: audioService.isSpeaking && audioService.activeComparisonStep != .user, size: 14, primaryColor: Theme.Colors.prepBlue)
                        Text("Nghe giọng mẫu")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                    }
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.Colors.prepBlueTint)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(activeAttemptID != nil || isWaitingForRecording || audioService.isRecordingSpeech)
                .opacity((activeAttemptID != nil || isWaitingForRecording || audioService.isRecordingSpeech) ? 0.55 : 1)
                .accessibilityLabel("Nghe giọng mẫu chuẩn từ \(targetWord)")

                Button {
                    guard activeAttemptID == nil, !isWaitingForRecording, !audioService.isRecordingSpeech else { return }
                    _ = audioService.speak(text: targetWord, accent: selectedAccent, kind: audioKind, speechRateMultiplier: AudioPlaybackSpeed.x0_75.rawValue)
                } label: {
                    HStack(spacing: 5) {
                        ScrollingoInlineIcon("tortoise.fill", size: 13, color: QuizPalette.primaryInk)
                        Text("Chậm")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                    }
                    .foregroundStyle(QuizPalette.primaryInk)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(QuizPalette.mutedSurface)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(activeAttemptID != nil || isWaitingForRecording || audioService.isRecordingSpeech)
                .opacity((activeAttemptID != nil || isWaitingForRecording || audioService.isRecordingSpeech) ? 0.55 : 1)
                .accessibilityLabel("Nghe mẫu tốc độ chậm cho từ \(targetWord)")

                Spacer(minLength: 4)

                HStack(spacing: 3) {
                    ForEach(PronunciationAccent.allCases) { acc in
                        let selected = (selectedAccent == acc)
                        Button {
                            preferredAccentRaw = acc.rawValue
                        } label: {
                            Text(acc.shortLabel)
                                .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2))
                                .foregroundStyle(selected ? .white : QuizPalette.secondaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(selected ? Theme.Colors.prepBlue : Color.clear)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(QuizPalette.mutedSurface)
                .clipShape(Capsule())
                .disabled(activeAttemptID != nil)
            }
            .disabled(isWaitingForRecording)

            VStack(spacing: 10) {
                Button {
                    if audioService.isRecordingSpeech {
                        let attemptID = activeAttemptID
                        Task {
                            guard activeAttemptID == attemptID else { return }
                            await audioService.stopRecordingAndFinalizeSpeech()
                            if let attemptID {
                                evaluateCurrentTranscriptOnce(for: attemptID)
                            }
                        }
                    } else {
                        startRecordingAttempt()
                    }
                } label: {
                    ZStack {
                        if audioService.isRecordingSpeech {
                            Circle()
                                .fill(Theme.Colors.coralRed.opacity(0.14))
                                .frame(width: 84, height: 84)
                        }
                        Circle()
                            .fill(audioService.isRecordingSpeech ? Theme.Colors.coralRed : Theme.Colors.prepBlue)
                            .frame(width: 68, height: 68)
                        ScrollingoInlineIcon(
                            audioService.isRecordingSpeech ? "stop.fill" : "mic.fill",
                            size: 24,
                            color: .white
                        )
                    }
                    .frame(height: 84)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(isWaitingForRecording)
                .accessibilityIdentifier("pronunciation_mic_record_button")
                .accessibilityLabel(audioService.isRecordingSpeech ? "Dừng thu âm và chấm điểm phát âm" : "Bắt đầu thu âm kiểm tra phát âm")

                if audioService.isRecordingSpeech && !audioService.recognizedTranscript.isEmpty {
                    Text("\"\(audioService.recognizedTranscript)\"")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                } else {
                    HStack(spacing: 6) {
                        if isWaitingForRecording {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityHidden(true)
                        }
                        Text(micPromptLabel)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 13.5, relativeTo: .footnote))
                            .foregroundStyle(audioService.isRecordingSpeech ? Theme.Colors.coralRed : QuizPalette.secondaryInk)
                    }
                }
            }
            .frame(maxWidth: .infinity)

            if audioService.hasUserRecordedAudio && !audioService.isRecordingSpeech && !isWaitingForRecording {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Button {
                            if audioService.isPlayingUserRecording && audioService.activeComparisonStep == nil {
                                audioService.stopUserRecordingPlayback()
                            } else {
                                audioService.playUserRecording()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                ScrollingoInlineIcon(
                                    (audioService.isPlayingUserRecording && audioService.activeComparisonStep == nil) ? "stop.fill" : "play.circle.fill",
                                    size: 14,
                                    color: Theme.Colors.learningGreenDepth
                                )
                                Text((audioService.isPlayingUserRecording && audioService.activeComparisonStep == nil) ? "Đang phát..." : "Nghe giọng bạn")
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(Theme.Colors.learningGreenDepth)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(Theme.Colors.learningGreen.opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("pronunciation_play_user_voice_button")

                        Button {
                            audioService.playComparisonSequence(
                                targetWord: targetWord,
                                accent: selectedAccent,
                                kind: audioKind,
                                sampleRateMultiplier: 1.0
                            )
                        } label: {
                            HStack(spacing: 5) {
                                ScrollingoInlineIcon(
                                    audioService.activeComparisonStep != nil ? "stop.circle.fill" : "arrow.left.arrow.right",
                                    size: 13,
                                    color: Theme.Colors.prepBlue
                                )
                                Text(audioService.activeComparisonStep == .sample
                                     ? "Đang đọc mẫu..."
                                     : (audioService.activeComparisonStep == .user ? "Đang phát giọng bạn..." : "So sánh 2 giọng"))
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(Theme.Colors.prepBlueTint)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("pronunciation_compare_voices_button")
                    }

                    if let userPlayErr = audioService.userPlaybackErrorMessage, !userPlayErr.isEmpty {
                        Text(userPlayErr)
                            .font(AppTypography.settingsDescription)
                            .foregroundStyle(Theme.Colors.coralRed)
                            .multilineTextAlignment(.center)
                    }
                }
            }

            if case .permissionDenied(let permissionMsg) = audioService.recordingState {
                VStack(spacing: 10) {
                    Text(permissionMsg)
                        .font(AppTypography.custom(.notoSansRegular, size: 13, relativeTo: .caption))
                        .foregroundStyle(QuizPalette.primaryInk)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 10) {
                        Button {
                            #if canImport(UIKit)
                            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(settingsURL)
                            }
                            #endif
                        } label: {
                            HStack(spacing: 5) {
                                ScrollingoInlineIcon("gearshape", size: 13, color: .white)
                                Text("Mở Cài đặt")
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Theme.Colors.prepBlue)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            startRecordingAttempt()
                        } label: {
                            Text("Thử lại")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                                .foregroundStyle(QuizPalette.primaryInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(QuizPalette.mutedSurface)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(Theme.Colors.prepBlueTint.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else if let failureMsg = activePronunciationFailureMessage,
                      !failureMsg.isEmpty,
                      !audioService.isRecordingSpeech,
                      !isWaitingForRecording {
                VStack(spacing: 8) {
                    Text(failureMsg)
                        .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .caption))
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .multilineTextAlignment(.center)
                    Button {
                        startRecordingAttempt()
                    } label: {
                        HStack(spacing: 5) {
                            ScrollingoInlineIcon("arrow.clockwise", size: 13, color: Theme.Colors.prepBlue)
                            Text("Thử thu âm lại")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .caption))
                        }
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.Colors.prepBlueTint)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(QuizPalette.mutedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if let assessmentResult {
                Divider()
                PronunciationAssessmentDetailCardView(result: assessmentResult, embedded: true)
            }
        }

        Group {
            if showsContainerBackground {
                inner
                    .padding(16)
                    .background(QuizPalette.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(QuizPalette.cardBorder, lineWidth: 1)
                    )
            } else {
                inner
            }
        }
        .onChange(of: targetWord) { _, _ in
            cancelRecordingAttempt()
            assessmentResult = nil
        }
        .onChange(of: audioService.recordingState) { previous, current in
            guard previous == .recording || previous == .processingSpeech,
                  current != .recording, current != .processingSpeech,
                  recordingStartTask == nil, let activeAttemptID else { return }
            evaluateCurrentTranscriptOnce(for: activeAttemptID)
        }
        .onDisappear {
            cancelRecordingAttempt()
        }
    }

    private func startRecordingAttempt() {
        guard !isWaitingForRecording, !audioService.isRecordingSpeech else { return }
        let attemptID = UUID()
        let accent = selectedAccent
        activeAttemptID = attemptID
        attemptContext = (targetWord, accent)
        assessmentResult = nil
        recordingStartTask = Task {
            guard !Task.isCancelled, activeAttemptID == attemptID else { return }
            await audioService.startRecordingSpeech(accent: accent, targetWord: targetWord)
            guard !Task.isCancelled, activeAttemptID == attemptID else { return }
            recordingStartTask = nil
            if !audioService.isRecordingSpeech && audioService.recordingState != .processingSpeech {
                if audioService.recordingState == .recordedReady || audioService.recordingState == .ready {
                    evaluateCurrentTranscriptOnce(for: attemptID)
                } else {
                    activeAttemptID = nil
                    attemptContext = nil
                }
            }
        }
    }

    private func cancelRecordingAttempt() {
        activeAttemptID = nil
        attemptContext = nil
        recordingStartTask?.cancel()
        recordingStartTask = nil
        audioService.cancelRecordingImmediately()
    }

    private func evaluateCurrentTranscriptOnce(for attemptID: UUID) {
        guard activeAttemptID == attemptID, let attemptContext, attemptContext.word == targetWord else { return }
        activeAttemptID = nil
        self.attemptContext = nil
        let candidates = [audioService.recognizedTranscript] + audioService.alternativeTranscripts
        guard candidates.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            if activePronunciationFailureMessage == nil {
                audioService.speechErrorMessage = "Chưa ghi nhận được giọng đọc. Hãy nhấn Micro và phát âm rõ từ vựng."
            }
            return
        }
        evaluateCurrentTranscript(accent: attemptContext.accent)
    }

    private func evaluateCurrentTranscript(accent: PronunciationAccent) {
        let evaluated = PronunciationAssessmentEngine.assess(
            targetWord: targetWord,
            targetIPA: targetIPA,
            ipaUK: ipaUK,
            ipaUS: ipaUS,
            recognizedTranscript: audioService.recognizedTranscript,
            segments: audioService.recognizedSegments,
            alternativeTranscripts: audioService.alternativeTranscripts,
            accent: accent,
            acousticMetrics: audioService.lastVoiceAcousticMetrics
        )
        assessmentResult = evaluated
        onEvaluated?(evaluated)
    }
}

// MARK: - V57.0 / V60.0 Smooth Scrubber, 6-Speed Bar & Seekable Audio Player

/// Thanh tua âm thanh mượt 60-120fps có thể chạm nhảy hoặc kéo trượt liên tục đến từng phần mười giây (không nhảy nấc theo từng từ).
public struct SmoothAudioScrubberView: View {
    public let progress: Double
    public let totalSeconds: Double
    public var accentColor: Color = Theme.Colors.prepBlue
    public var onScrubStateChanged: ((Bool, Double) -> Void)? = nil
    public let onCommitSeek: (Double) -> Void

    @State private var isDragging: Bool = false
    @State private var draggedProgress: Double = 0
    @State private var lastDragHapticBucket: Int = -1

    public init(
        progress: Double,
        totalSeconds: Double,
        accentColor: Color = Theme.Colors.prepBlue,
        onScrubStateChanged: ((Bool, Double) -> Void)? = nil,
        onCommitSeek: @escaping (Double) -> Void
    ) {
        self.progress = progress
        self.totalSeconds = totalSeconds
        self.accentColor = accentColor
        self.onScrubStateChanged = onScrubStateChanged
        self.onCommitSeek = onCommitSeek
    }

    private var effectiveProgress: Double {
        let raw = isDragging ? draggedProgress : progress
        return min(1.0, max(0.0, raw))
    }

    private var floatingPreviewText: String {
        let targetSec = max(0, totalSeconds) * effectiveProgress
        return String(format: "%.1fs", targetSec)
    }

    public var body: some View {
        GeometryReader { geo in
            let width = max(24, geo.size.width)
            let thumbDiameter: CGFloat = isDragging ? 24 : 18
            let trackHeight: CGFloat = isDragging ? 11 : 8
            let usableSpan = max(1, width - thumbDiameter)
            let fillWidth = max(trackHeight * 0.6, min(width, CGFloat(effectiveProgress) * width))
            let thumbOffsetX = CGFloat(effectiveProgress) * usableSpan

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(QuizPalette.mutedSurface)
                    .frame(height: trackHeight)

                Capsule()
                    .fill(accentColor)
                    .frame(width: fillWidth, height: trackHeight)
                    .overlay(alignment: .top) {
                        if effectiveProgress > 0.03 {
                            Capsule()
                                .fill(Color.white.opacity(0.32))
                                .frame(height: max(2, trackHeight * 0.28))
                                .padding(.horizontal, 4)
                                .padding(.top, 1.5)
                        }
                    }

                Circle()
                    .fill(Color.white)
                    .frame(width: thumbDiameter, height: thumbDiameter)
                    .overlay(
                        Circle()
                            .stroke(accentColor, lineWidth: isDragging ? 3.5 : 3)
                    )
                    .shadow(color: accentColor.opacity(isDragging ? 0.30 : 0.18), radius: isDragging ? 7 : 3, y: 2)
                    .overlay(alignment: .top) {
                        if isDragging {
                            Text(floatingPreviewText)
                                .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption, monospacedDigits: true))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(accentColor)
                                .clipShape(Capsule())
                                .shadow(color: Color.black.opacity(0.16), radius: 4, y: 2)
                                .fixedSize()
                                .offset(y: -34)
                                .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        }
                    }
                    .offset(x: thumbOffsetX)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let newProgress = min(1.0, max(0.0, Double(value.location.x / width)))
                        if !isDragging {
                            isDragging = true
                            #if canImport(UIKit)
                            UISelectionFeedbackGenerator().selectionChanged()
                            #endif
                        }
                        draggedProgress = newProgress
                        let bucket = Int((newProgress * 20).rounded())
                        if bucket != lastDragHapticBucket {
                            lastDragHapticBucket = bucket
                        }
                        onScrubStateChanged?(true, newProgress)
                    }
                    .onEnded { value in
                        let finalProgress = min(1.0, max(0.0, Double(value.location.x / width)))
                        draggedProgress = finalProgress
                        isDragging = false
                        onScrubStateChanged?(false, finalProgress)
                        onCommitSeek(finalProgress)
                    }
            )
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isDragging)
        }
        .frame(height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Thanh tua thời gian phát")
        .accessibilityValue("\(Int((effectiveProgress * 100).rounded())) phần trăm")
        .accessibilityAdjustableAction { direction in
            let step = 0.05
            switch direction {
            case .increment:
                onCommitSeek(min(1.0, effectiveProgress + step))
            case .decrement:
                onCommitSeek(max(0.0, effectiveProgress - step))
            @unknown default:
                break
            }
        }
    }
}

/// Điều khiển chọn tốc độ nghe gọn gàng dạng SwiftUI `Menu` (`Tốc độ: 1×`), thay cho dãy nút ngang chật.
public struct PlaybackSpeedSelectorBar: View {
    @Binding public var selectedSpeed: AudioPlaybackSpeed
    @ObservedObject public var audioService: AudioService
    public var showHeaderSummary: Bool = true
    public var onSpeedChanged: ((AudioPlaybackSpeed) -> Void)? = nil

    public init(
        selectedSpeed: Binding<AudioPlaybackSpeed>,
        audioService: AudioService,
        showHeaderSummary: Bool = true,
        onSpeedChanged: ((AudioPlaybackSpeed) -> Void)? = nil
    ) {
        self._selectedSpeed = selectedSpeed
        self.audioService = audioService
        self.showHeaderSummary = showHeaderSummary
        self.onSpeedChanged = onSpeedChanged
    }

    public var body: some View {
        Menu {
            ForEach(AudioPlaybackSpeed.allCases) { speed in
                Button {
                    #if canImport(UIKit)
                    UISelectionFeedbackGenerator().selectionChanged()
                    #endif
                    selectedSpeed = speed
                    audioService.setPlaybackSpeed(speed)
                    onSpeedChanged?(speed)
                } label: {
                    if speed == selectedSpeed {
                        Label(speed.menuOptionTitle, systemImage: "checkmark")
                    } else {
                        Text(speed.menuOptionTitle)
                    }
                }
                .accessibilityIdentifier("speed_chip_\(speed.displayLabel)")
            }
        } label: {
            HStack(spacing: 6) {
                ScrollingoInlineIcon(
                    selectedSpeed.rawValue < 1.0 ? "tortoise.fill" : (selectedSpeed.rawValue > 1.0 ? "hare.fill" : "gauge.with.needle"),
                    size: 13,
                    color: selectedSpeed == .x1_0 ? QuizPalette.secondaryInk : Theme.Colors.prepBlue
                )

                Text(selectedSpeed.compactMenuTriggerTitle)
                    .font(AppTypography.playbackSpeedLabel)
                    .foregroundStyle(QuizPalette.primaryInk)
                    .lineLimit(1)

                ScrollingoInlineIcon("chevron.up.chevron.down", size: 10, color: QuizPalette.secondaryInk)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(QuizPalette.mutedSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(selectedSpeed == .x1_0 ? QuizPalette.cardBorder : Theme.Colors.prepBlue.opacity(0.35), lineWidth: 1)
            )
        }
        .accessibilityLabel(selectedSpeed.voiceOverLabel)
        .accessibilityIdentifier("player_speed_toggle_button")
    }
}

public struct SeekableAudioPlayerControlCard: View {
    public let listeningTitle: String
    public let transcriptText: String
    public let translationText: String?
    public let allowsTranscriptDisplay: Bool
    public let accent: PronunciationAccent
    @Binding public var playbackSpeed: AudioPlaybackSpeed
    @ObservedObject public var audioService: AudioService
    @ObservedObject private var timeline: AudioTimelineModel
    public var isCompact: Bool = false
    public let onTogglePlayPause: () -> Void
    public let onSeekProgress: (Double) -> Void

    @State private var isDraggingSlider: Bool = false
    @State private var draggedProgress: Double = 0

    public init(
        listeningTitle: String,
        transcriptText: String,
        translationText: String? = nil,
        allowsTranscriptDisplay: Bool,
        accent: PronunciationAccent,
        playbackSpeed: Binding<AudioPlaybackSpeed>,
        audioService: AudioService,
        isCompact: Bool = false,
        onTogglePlayPause: @escaping () -> Void,
        onSeekProgress: @escaping (Double) -> Void
    ) {
        self.listeningTitle = listeningTitle
        self.transcriptText = transcriptText
        self.translationText = translationText
        self.allowsTranscriptDisplay = allowsTranscriptDisplay
        self.accent = accent
        self._playbackSpeed = playbackSpeed
        self.audioService = audioService
        self._timeline = ObservedObject(wrappedValue: audioService.timeline)
        self.isCompact = isCompact
        self.onTogglePlayPause = onTogglePlayPause
        self.onSeekProgress = onSeekProgress
    }

    /// Tương thích ngược nếu caller cũ còn dùng binding Bool chậm/chuẩn.
    public init(
        listeningTitle: String,
        transcriptText: String,
        translationText: String? = nil,
        allowsTranscriptDisplay: Bool,
        accent: PronunciationAccent,
        isSlowRate: Binding<Bool>,
        audioService: AudioService,
        onTogglePlayPause: @escaping () -> Void,
        onSeekProgress: @escaping (Double) -> Void
    ) {
        let mappedBinding = Binding<AudioPlaybackSpeed>(
            get: { isSlowRate.wrappedValue ? .x0_75 : .x1_0 },
            set: { newSpeed in
                isSlowRate.wrappedValue = (newSpeed.rawValue < 1.0)
            }
        )
        self.init(
            listeningTitle: listeningTitle,
            transcriptText: transcriptText,
            translationText: translationText,
            allowsTranscriptDisplay: allowsTranscriptDisplay,
            accent: accent,
            playbackSpeed: mappedBinding,
            audioService: audioService,
            isCompact: false,
            onTogglePlayPause: onTogglePlayPause,
            onSeekProgress: onSeekProgress
        )
    }

    private var isActiveCardText: Bool {
        audioService.activePlaybackFullText == transcriptText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var effectiveTotalSeconds: Double {
        if isActiveCardText && timeline.totalSeconds > 0 {
            return timeline.totalSeconds
        }
        if isActiveCardText && audioService.playbackTotalSeconds > 0 {
            return audioService.playbackTotalSeconds
        }
        return AudioService.estimateDurationSeconds(
            for: transcriptText,
            rateMultiplier: playbackSpeed.rawValue
        )
    }

    private var currentProgress: Double {
        if isDraggingSlider { return draggedProgress }
        guard isActiveCardText else { return 0 }
        return min(1.0, max(0.0, timeline.progress))
    }

    private var displayedElapsedSeconds: Double {
        if isDraggingSlider {
            return max(0, effectiveTotalSeconds * draggedProgress)
        }
        guard isActiveCardText else { return 0 }
        return max(0, timeline.elapsedSeconds)
    }

    private var elapsedClockText: String {
        AudioService.formatPlaybackClock(displayedElapsedSeconds)
    }

    private var totalClockText: String {
        AudioService.formatPlaybackClock(effectiveTotalSeconds)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !listeningTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(listeningTitle)
                    .font(AppTypography.listeningTitle)
                    .foregroundStyle(QuizPalette.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if allowsTranscriptDisplay && !transcriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: AppTypography.paragraphSpacing) {
                    SynchronizedTranscriptTextView(
                        text: transcriptText,
                        activeRange: (isActiveCardText && !isDraggingSlider) ? audioService.activeSpokenRange : nil,
                        allowsTranscriptDisplay: allowsTranscriptDisplay,
                        hasVerifiedTiming: audioService.hasVerifiedWordTiming && !isDraggingSlider
                    )

                    if let translation = translationText?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !translation.isEmpty {
                        Text(translation)
                            .font(AppTypography.listeningTranslation)
                            .foregroundStyle(QuizPalette.secondaryInk)
                            .lineSpacing(AppTypography.readingLineSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !isCompact {
                // Thanh tua mượt rộng hết bề ngang thẻ
                SmoothAudioScrubberView(
                    progress: currentProgress,
                    totalSeconds: effectiveTotalSeconds,
                    accentColor: Theme.Colors.prepBlue,
                    onScrubStateChanged: { scrubbing, frac in
                        isDraggingSlider = scrubbing
                        draggedProgress = frac
                        audioService.timeline.isScrubbing = scrubbing
                        if scrubbing {
                            audioService.timeline.progress = frac
                            audioService.timeline.elapsedSeconds = effectiveTotalSeconds * frac
                        }
                    },
                    onCommitSeek: { finalFraction in
                        isDraggingSlider = false
                        audioService.timeline.isScrubbing = false
                        onSeekProgress(finalFraction)
                    }
                )
            }

            // Hàng điều khiển chính: Play/Pause, -5s/+5s (ở chế độ đầy đủ), lặp lại, phát lại từ đầu & đồng hồ + Tốc độ Menu
            HStack(spacing: 8) {
                Button {
                    onTogglePlayPause()
                } label: {
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon(
                            (audioService.isSpeaking && isActiveCardText) ? "pause.fill" : "play.fill",
                            size: 14,
                            color: .white
                        )
                        if isCompact {
                            Text((audioService.isSpeaking && isActiveCardText) ? "Tạm dừng" : "Nghe")
                                .font(AppTypography.secondaryButton)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 16 : 0)
                    .frame(width: isCompact ? nil : 42, height: 42)
                    .background(Theme.Colors.prepBlue)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel((audioService.isSpeaking && isActiveCardText) ? "Tạm dừng phát" : (audioService.isPaused && isActiveCardText ? "Phát tiếp từ vị trí hiện tại" : "Phát âm thanh"))

                if !isCompact {
                    skipSecondsButton(label: "-5s", icon: "gobackward.5", delta: -5.0)
                    skipSecondsButton(label: "+5s", icon: "goforward.5", delta: 5.0)
                }

                Button {
                    audioService.configurePreviewMetadata(for: transcriptText, rateMultiplier: playbackSpeed.rawValue)
                    if isActiveCardText && (audioService.isSpeaking || audioService.isPaused) {
                        audioService.restartActivePlayback()
                    } else {
                        onTogglePlayPause()
                        onSeekProgress(0)
                    }
                } label: {
                    ScrollingoInlineIcon("backward.end.fill", size: 13, color: QuizPalette.primaryInk)
                        .frame(width: 34, height: 34)
                        .background(QuizPalette.mutedSurface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Phát lại từ đầu")

                Button {
                    audioService.toggleLoopingPlayback()
                } label: {
                    ScrollingoInlineIcon(
                        "repeat",
                        size: 13,
                        color: audioService.isLoopingPlayback ? Theme.Colors.prepBlue : QuizPalette.secondaryInk
                    )
                    .frame(width: 34, height: 34)
                    .background(audioService.isLoopingPlayback ? Theme.Colors.prepBlueTint : QuizPalette.mutedSurface)
                    .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(audioService.isLoopingPlayback ? "Đang bật lặp lại, chạm để tắt" : "Bật lặp lại")

                Spacer(minLength: 4)

                if !isCompact {
                    Text("\(elapsedClockText) / \(totalClockText)")
                        .font(AppTypography.playbackClock)
                        .foregroundStyle(QuizPalette.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .accessibilityIdentifier("player_clock_label")
                } else {
                    PlaybackSpeedSelectorBar(
                        selectedSpeed: $playbackSpeed,
                        audioService: audioService,
                        showHeaderSummary: false
                    )
                }
            }

            if !isCompact {
                HStack {
                    PlaybackSpeedSelectorBar(
                        selectedSpeed: $playbackSpeed,
                        audioService: audioService,
                        showHeaderSummary: false
                    )
                    Spacer()
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QuizPalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(QuizPalette.cardBorder, lineWidth: 1)
        )
        .onAppear {
            audioService.configurePreviewMetadata(for: transcriptText, rateMultiplier: playbackSpeed.rawValue)
        }
        .task(id: "\(transcriptText)|\(accent.rawValue)") {
            audioService.configurePreviewMetadata(for: transcriptText, rateMultiplier: playbackSpeed.rawValue)
            audioService.prewarmSeekableAudio(text: transcriptText, accent: accent)
        }
        .onChange(of: playbackSpeed) { _, newSpeed in
            audioService.setPlaybackSpeed(newSpeed)
        }
    }

    private func skipSecondsButton(label: String, icon: String, delta: Double) -> some View {
        Button {
            let stepRatio = delta / max(0.5, effectiveTotalSeconds)
            let target = min(1.0, max(0.0, currentProgress + stepRatio))
            onSeekProgress(target)
        } label: {
            ScrollingoInlineIcon(icon, size: 14, color: QuizPalette.primaryInk)
                .frame(width: 36, height: 34)
                .background(QuizPalette.mutedSurface)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(delta < 0 ? "Tua lùi 5 giây" : "Tua tới 5 giây")
    }
}

