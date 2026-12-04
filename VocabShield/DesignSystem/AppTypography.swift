import SwiftUI
import Foundation
import CoreText
#if canImport(UIKit)
import UIKit
#endif

/// Các font face tĩnh đã đóng gói local trong Bundle của Scrollingo và Widget Extension (OFL 1.1).
/// Chỉ sử dụng đúng hai họ font đã chốt: Montserrat Semibold (600) và Noto Sans (Regular 400 / Medium 500 / Semibold 600).
public enum ScrollingoFontFace: String, CaseIterable, Sendable {
    case montserratSemiBold
    case notoSansRegular
    case notoSansMedium
    case notoSansSemiBold

    /// Tên PostScript chính xác được đọc trực tiếp từ CoreText metadata của tệp `.ttf`.
    public var postScriptName: String {
        switch self {
        case .montserratSemiBold: return "Montserrat-SemiBold"
        case .notoSansRegular: return "NotoSans-Regular"
        case .notoSansMedium: return "NotoSans-Medium"
        case .notoSansSemiBold: return "NotoSans-SemiBold"
        }
    }

    public var expectedFamilyName: String {
        switch self {
        case .montserratSemiBold: return "Montserrat"
        case .notoSansRegular, .notoSansMedium, .notoSansSemiBold: return "Noto Sans"
        }
    }

    public var weightNumber: Int {
        switch self {
        case .montserratSemiBold: return 600
        case .notoSansRegular: return 400
        case .notoSansMedium: return 500
        case .notoSansSemiBold: return 600
        }
    }

    public var weightDisplayName: String {
        switch self {
        case .montserratSemiBold: return "Semibold (600)"
        case .notoSansRegular: return "Regular (400)"
        case .notoSansMedium: return "Medium (500)"
        case .notoSansSemiBold: return "Semibold (600)"
        }
    }

    public var resourceFileName: String {
        "\(postScriptName).ttf"
    }

    public var licenseFileName: String {
        switch self {
        case .montserratSemiBold: return "Montserrat-OFL.txt"
        case .notoSansRegular, .notoSansMedium, .notoSansSemiBold: return "NotoSans-OFL.txt"
        }
    }
}

/// Toàn bộ vai trò typography đã chốt trong 4 bảng chuẩn (§2–§5), hỗ trợ Dynamic Type đầy đủ qua `Font.custom(_:size:relativeTo:)`.
public enum TypographyRole: String, CaseIterable, Sendable, Identifiable {
    // §2. Tiêu đề và nhận diện (5 vai trò chính + 1 vai trò con nội dòng)
    case brandIntroTitle
    case screenTitle
    case sectionHeading
    case cardTopicTitle
    case prominentMetric
    case prominentMetricDescription

    // §3. Màn hình học từ mới (9 vai trò chính + 2 vai trò con nội dòng)
    case studyCardPrimaryWord
    case listVocabularyWord
    case ipaText
    case partOfSpeech
    case primaryMeaning
    case usageExplanation
    case exampleSentence
    case exampleTargetWordHighlight
    case exampleTranslation
    case relatedPhrase
    case relatedPhraseGroupTitle

    // §4. Luyện nghe và bài tập (9 vai trò chính)
    case listeningTitle
    case listeningTranscript
    case listeningActiveSegment
    case listeningTranslation
    case exerciseQuestionPrompt
    case exerciseAnswerOption
    case postAnswerExplanation
    case playbackClock
    case playbackSpeedLabel

    // §5. Nút, biểu mẫu và thông tin phụ (7 vai trò chính)
    case primaryButton
    case secondaryButton
    case textInputAndSearch
    case settingsLabel
    case settingsDescription
    case metadataLabel
    case errorOrEmptyState

    public var id: String { rawValue }

    /// 30 hàng vai trò chính của 4 bảng đặc tả (§2: 5, §3: 9, §4: 9, §5: 7).
    public static var primaryThirtyRoles: [TypographyRole] {
        [
            .brandIntroTitle,
            .screenTitle,
            .sectionHeading,
            .cardTopicTitle,
            .prominentMetric,
            .studyCardPrimaryWord,
            .listVocabularyWord,
            .ipaText,
            .partOfSpeech,
            .primaryMeaning,
            .usageExplanation,
            .exampleSentence,
            .exampleTranslation,
            .relatedPhrase,
            .listeningTitle,
            .listeningTranscript,
            .listeningActiveSegment,
            .listeningTranslation,
            .exerciseQuestionPrompt,
            .exerciseAnswerOption,
            .postAnswerExplanation,
            .playbackClock,
            .playbackSpeedLabel,
            .primaryButton,
            .secondaryButton,
            .textInputAndSearch,
            .settingsLabel,
            .settingsDescription,
            .metadataLabel,
            .errorOrEmptyState
        ]
    }

    public var tableSection: String {
        switch self {
        case .brandIntroTitle, .screenTitle, .sectionHeading, .cardTopicTitle, .prominentMetric, .prominentMetricDescription:
            return "2. Tiêu đề và nhận diện"
        case .studyCardPrimaryWord, .listVocabularyWord, .ipaText, .partOfSpeech, .primaryMeaning, .usageExplanation,
             .exampleSentence, .exampleTargetWordHighlight, .exampleTranslation, .relatedPhrase, .relatedPhraseGroupTitle:
            return "3. Màn hình học từ mới"
        case .listeningTitle, .listeningTranscript, .listeningActiveSegment, .listeningTranslation,
             .exerciseQuestionPrompt, .exerciseAnswerOption, .postAnswerExplanation, .playbackClock, .playbackSpeedLabel:
            return "4. Luyện nghe và bài tập"
        case .primaryButton, .secondaryButton, .textInputAndSearch, .settingsLabel, .settingsDescription, .metadataLabel, .errorOrEmptyState:
            return "5. Nút, biểu mẫu và thông tin phụ"
        }
    }

    public var vietnameseRoleName: String {
        switch self {
        case .brandIntroTitle: return "Tên Scrollingo trên màn giới thiệu"
        case .screenTitle: return "Tiêu đề màn hình"
        case .sectionHeading: return "Tiêu đề nhóm nội dung"
        case .cardTopicTitle: return "Tên bài học hoặc chủ đề trên thẻ"
        case .prominentMetric: return "Số liệu nổi bật"
        case .prominentMetricDescription: return "Mô tả bên dưới số liệu nổi bật"
        case .studyCardPrimaryWord: return "Từ vựng chính trên thẻ học"
        case .listVocabularyWord: return "Từ vựng trong danh sách"
        case .ipaText: return "Phiên âm IPA"
        case .partOfSpeech: return "Từ loại"
        case .primaryMeaning: return "Nghĩa tiếng Việt chính"
        case .usageExplanation: return "Giải thích cách dùng, sắc thái nghĩa"
        case .exampleSentence: return "Câu ví dụ tiếng Anh"
        case .exampleTargetWordHighlight: return "Từ mục tiêu trong câu ví dụ"
        case .exampleTranslation: return "Bản dịch câu ví dụ"
        case .relatedPhrase: return "Cụm từ liên quan, đồng nghĩa, trái nghĩa"
        case .relatedPhraseGroupTitle: return "Tên nhóm cụm từ liên quan, đồng nghĩa, trái nghĩa"
        case .listeningTitle: return "Tên bài nghe"
        case .listeningTranscript: return "Hội thoại hoặc transcript"
        case .listeningActiveSegment: return "Câu hoặc từ đang phát"
        case .listeningTranslation: return "Bản dịch đoạn nghe"
        case .exerciseQuestionPrompt: return "Câu hỏi bài tập"
        case .exerciseAnswerOption: return "Nội dung đáp án"
        case .postAnswerExplanation: return "Giải thích sau khi trả lời"
        case .playbackClock: return "Thời gian phát và tổng thời lượng"
        case .playbackSpeedLabel: return "Nhãn tốc độ nghe"
        case .primaryButton: return "Nút chính"
        case .secondaryButton: return "Nút phụ"
        case .textInputAndSearch: return "Ô tìm kiếm và ô nhập câu trả lời"
        case .settingsLabel: return "Nhãn trong Cài đặt"
        case .settingsDescription: return "Mô tả Cài đặt và hướng dẫn ngắn"
        case .metadataLabel: return "Nhãn trình độ, tiến độ và thông tin bổ sung"
        case .errorOrEmptyState: return "Thông báo lỗi hoặc trạng thái trống"
        }
    }

    public var face: ScrollingoFontFace {
        switch self {
        case .brandIntroTitle, .screenTitle, .sectionHeading, .cardTopicTitle, .prominentMetric,
             .studyCardPrimaryWord, .listVocabularyWord, .listeningTitle:
            return .montserratSemiBold

        case .exampleTargetWordHighlight, .primaryButton:
            return .notoSansSemiBold

        case .partOfSpeech, .primaryMeaning, .relatedPhraseGroupTitle, .exerciseQuestionPrompt,
             .playbackClock, .playbackSpeedLabel, .secondaryButton, .settingsLabel, .metadataLabel:
            return .notoSansMedium

        case .prominentMetricDescription, .ipaText, .usageExplanation, .exampleSentence, .exampleTranslation,
             .relatedPhrase, .listeningTranscript, .listeningActiveSegment, .listeningTranslation,
             .exerciseAnswerOption, .postAnswerExplanation, .textInputAndSearch, .settingsDescription, .errorOrEmptyState:
            return .notoSansRegular
        }
    }

    public var defaultPointSize: CGFloat {
        switch self {
        case .brandIntroTitle, .studyCardPrimaryWord:
            return 32
        case .screenTitle, .prominentMetric:
            return 28
        case .listeningTitle:
            return 24
        case .sectionHeading:
            return 20
        case .cardTopicTitle, .listVocabularyWord, .ipaText, .primaryMeaning, .exampleSentence,
             .exampleTargetWordHighlight, .listeningTranscript, .listeningActiveSegment, .exerciseQuestionPrompt:
            return 18
        case .usageExplanation, .exerciseAnswerOption, .postAnswerExplanation, .primaryButton, .textInputAndSearch:
            return 17
        case .exampleTranslation, .relatedPhrase, .relatedPhraseGroupTitle, .listeningTranslation,
             .secondaryButton, .settingsLabel, .errorOrEmptyState:
            return 16
        case .prominentMetricDescription, .partOfSpeech, .playbackClock, .playbackSpeedLabel,
             .settingsDescription, .metadataLabel:
            return 14
        }
    }

    public var relativeTo: Font.TextStyle {
        switch self {
        case .brandIntroTitle, .studyCardPrimaryWord:
            return .largeTitle
        case .screenTitle, .prominentMetric:
            return .title
        case .listeningTitle:
            return .title2
        case .sectionHeading:
            return .title3
        case .cardTopicTitle, .listVocabularyWord, .primaryMeaning, .exerciseQuestionPrompt, .primaryButton:
            return .headline
        case .ipaText, .usageExplanation, .exampleSentence, .exampleTargetWordHighlight,
             .listeningTranscript, .listeningActiveSegment, .exerciseAnswerOption, .postAnswerExplanation, .textInputAndSearch:
            return .body
        case .exampleTranslation, .relatedPhrase, .relatedPhraseGroupTitle, .listeningTranslation,
             .secondaryButton, .settingsLabel, .errorOrEmptyState:
            return .callout
        case .prominentMetricDescription, .partOfSpeech, .metadataLabel:
            return .subheadline
        case .settingsDescription:
            return .footnote
        case .playbackClock, .playbackSpeedLabel:
            return .caption
        }
    }

    #if canImport(UIKit)
    public var uiTextStyle: UIFont.TextStyle {
        switch relativeTo {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .body: return .body
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        @unknown default: return .body
        }
    }
    #endif

    public var usesMonospacedDigits: Bool {
        self == .playbackClock
    }
}

/// Hệ thống Typography chính thức của Scrollingo: Montserrat Semibold (600) + Noto Sans (400 / 500 / 600).
public enum AppTypography {
    public static let readingLineSpacing: CGFloat = 4
    public static let paragraphSpacing: CGFloat = 12

    private static let fontRegistrationOnce: Void = {
        registerFontsInternal()
    }()

    /// Đăng ký tĩnh mọi tệp font `.ttf` đã đóng gói local vào tiến trình hiện tại (idempotent, không dùng mạng).
    @discardableResult
    public static func registerBundledFontsIfNeeded() -> [String] {
        _ = fontRegistrationOnce
        return verifyLoadedFontPostScriptNames()
    }

    private static func registerFontsInternal() {
        var searchBundles: [Bundle] = [.main] + Bundle.allBundles + Bundle.allFrameworks
        if let appBundle = searchBundles.first(where: { $0.bundleURL.pathExtension == "app" }) {
            searchBundles.insert(appBundle, at: 0)
        }
        var seenURLs = Set<URL>()

        for face in ScrollingoFontFace.allCases {
            var candidateURLs: [URL] = []
            for bundle in searchBundles {
                if let direct = bundle.url(forResource: face.postScriptName, withExtension: "ttf") {
                    candidateURLs.append(direct)
                }
                if let sub = bundle.url(forResource: face.postScriptName, withExtension: "ttf", subdirectory: "Fonts") {
                    candidateURLs.append(sub)
                }
                if let sub2 = bundle.url(forResource: face.postScriptName, withExtension: "ttf", subdirectory: "Resources/Fonts") {
                    candidateURLs.append(sub2)
                }
            }
            for url in candidateURLs where seenURLs.insert(url).inserted {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    public static func verifyLoadedFontPostScriptNames() -> [String] {
        #if canImport(UIKit)
        return ScrollingoFontFace.allCases.compactMap { face in
            UIFont(name: face.postScriptName, size: 16)?.fontName
        }
        #else
        return ScrollingoFontFace.allCases.map(\.postScriptName)
        #endif
    }

    public static func bundledFontURL(for face: ScrollingoFontFace) -> URL? {
        let bundles: [Bundle] = [.main] + Bundle.allBundles + Bundle.allFrameworks
        for bundle in bundles {
            if let direct = bundle.url(forResource: face.postScriptName, withExtension: "ttf") {
                return direct
            }
            if let sub = bundle.url(forResource: face.postScriptName, withExtension: "ttf", subdirectory: "Fonts") {
                return sub
            }
            if let sub2 = bundle.url(forResource: face.postScriptName, withExtension: "ttf", subdirectory: "Resources/Fonts") {
                return sub2
            }
        }
        return nil
    }

    public static func bundledLicenseURL(for fileName: String) -> URL? {
        let stem = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        let bundles: [Bundle] = [.main] + Bundle.allBundles + Bundle.allFrameworks
        for bundle in bundles {
            if let direct = bundle.url(forResource: stem, withExtension: ext) {
                return direct
            }
            if let sub = bundle.url(forResource: stem, withExtension: ext, subdirectory: "Fonts") {
                return sub
            }
            if let sub2 = bundle.url(forResource: stem, withExtension: ext, subdirectory: "Resources/Fonts") {
                return sub2
            }
        }
        return nil
    }

    public static func font(_ role: TypographyRole) -> Font {
        _ = registerBundledFontsIfNeeded()
        let base = Font.custom(role.face.postScriptName, size: role.defaultPointSize, relativeTo: role.relativeTo)
        if role.usesMonospacedDigits {
            return base.monospacedDigit()
        }
        return base
    }

    /// Hỗ trợ tạo font cỡ tùy chỉnh theo tỷ lệ Dynamic Type cho đồng hồ hoặc badge đặc biệt từ đúng 4 face đã chốt.
    public static func custom(
        _ face: ScrollingoFontFace,
        size: CGFloat,
        relativeTo textStyle: Font.TextStyle,
        monospacedDigits: Bool = false
    ) -> Font {
        _ = registerBundledFontsIfNeeded()
        let base = Font.custom(face.postScriptName, size: size, relativeTo: textStyle)
        return monospacedDigits ? base.monospacedDigit() : base
    }

    #if canImport(UIKit)
    public static func scaledUIFont(
        _ role: TypographyRole,
        compatibleWith traitCollection: UITraitCollection? = nil
    ) -> UIFont? {
        _ = registerBundledFontsIfNeeded()
        guard let rawFont = UIFont(name: role.face.postScriptName, size: role.defaultPointSize) else {
            return nil
        }
        let configuredFont: UIFont
        if role.usesMonospacedDigits {
            let featureSettings: [[UIFontDescriptor.FeatureKey: Any]] = [[
                .type: kNumberSpacingType,
                .selector: kMonospacedNumbersSelector
            ]]
            let descriptor = rawFont.fontDescriptor.addingAttributes([.featureSettings: featureSettings])
            configuredFont = UIFont(descriptor: descriptor, size: role.defaultPointSize)
        } else {
            configuredFont = rawFont
        }
        return UIFontMetrics(forTextStyle: role.uiTextStyle).scaledFont(for: configuredFont, compatibleWith: traitCollection)
    }
    #endif

    // MARK: - Role Accessors (§2–§5)
    public static var brandIntroTitle: Font { font(.brandIntroTitle) }
    public static var screenTitle: Font { font(.screenTitle) }
    public static var sectionHeading: Font { font(.sectionHeading) }
    public static var cardTopicTitle: Font { font(.cardTopicTitle) }
    public static var prominentMetric: Font { font(.prominentMetric) }
    public static var prominentMetricDescription: Font { font(.prominentMetricDescription) }

    public static var studyCardPrimaryWord: Font { font(.studyCardPrimaryWord) }
    public static var listVocabularyWord: Font { font(.listVocabularyWord) }
    public static var ipaText: Font { font(.ipaText) }
    public static var partOfSpeech: Font { font(.partOfSpeech) }
    public static var primaryMeaning: Font { font(.primaryMeaning) }
    public static var usageExplanation: Font { font(.usageExplanation) }
    public static var exampleSentence: Font { font(.exampleSentence) }
    public static var exampleTargetWordHighlight: Font { font(.exampleTargetWordHighlight) }
    public static var exampleTranslation: Font { font(.exampleTranslation) }
    public static var relatedPhrase: Font { font(.relatedPhrase) }
    public static var relatedPhraseGroupTitle: Font { font(.relatedPhraseGroupTitle) }

    public static var listeningTitle: Font { font(.listeningTitle) }
    public static var listeningTranscript: Font { font(.listeningTranscript) }
    public static var listeningActiveSegment: Font { font(.listeningActiveSegment) }
    public static var listeningTranslation: Font { font(.listeningTranslation) }
    public static var exerciseQuestionPrompt: Font { font(.exerciseQuestionPrompt) }
    public static var exerciseAnswerOption: Font { font(.exerciseAnswerOption) }
    public static var postAnswerExplanation: Font { font(.postAnswerExplanation) }
    public static var playbackClock: Font { font(.playbackClock) }
    public static var playbackSpeedLabel: Font { font(.playbackSpeedLabel) }

    public static var primaryButton: Font { font(.primaryButton) }
    public static var secondaryButton: Font { font(.secondaryButton) }
    public static var textInputAndSearch: Font { font(.textInputAndSearch) }
    public static var settingsLabel: Font { font(.settingsLabel) }
    public static var settingsDescription: Font { font(.settingsDescription) }
    public static var metadataLabel: Font { font(.metadataLabel) }
    public static var errorOrEmptyState: Font { font(.errorOrEmptyState) }
}

/// Tạo `AttributedString` cho transcript luyện nghe: giữ nguyên tuyệt đối `Noto Sans Regular 18 pt`,
/// cùng cỡ Dynamic Type và weight `400`, chỉ đổi nền hoặc màu đánh dấu khi có mốc thời gian đã xác minh và bước học cho phép.
public enum SynchronizedTranscriptHighlighter {
    public static func makeAttributedTranscript(
        text: String,
        activeRange: NSRange?,
        isHighlightEnabled: Bool,
        baseForeground: Color,
        highlightForeground: Color,
        highlightBackground: Color
    ) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.font = AppTypography.listeningTranscript
        attributed.foregroundColor = baseForeground

        guard isHighlightEnabled, let range = activeRange, range.location != NSNotFound, range.length > 0 else {
            return attributed
        }

        let nsText = text as NSString
        guard range.location >= 0, range.location + range.length <= nsText.length,
              let swiftRange = Range(range, in: text),
              let attrStart = AttributedString.Index(swiftRange.lowerBound, within: attributed),
              let attrEnd = AttributedString.Index(swiftRange.upperBound, within: attributed),
              attrStart < attrEnd else {
            return attributed
        }

        attributed[attrStart..<attrEnd].foregroundColor = highlightForeground
        attributed[attrStart..<attrEnd].backgroundColor = highlightBackground
        return attributed
    }

    #if canImport(UIKit)
    public static func makeUIKitAttributedTranscript(
        text: String,
        activeRange: NSRange?,
        isHighlightEnabled: Bool,
        compatibleWith traitCollection: UITraitCollection? = nil
    ) -> NSAttributedString {
        let baseFont = AppTypography.scaledUIFont(.listeningTranscript, compatibleWith: traitCollection)
            ?? UIFont.systemFont(ofSize: 18, weight: .regular)
        let mutable = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: baseFont,
                .foregroundColor: UIColor.label
            ]
        )
        let nsText = text as NSString
        if isHighlightEnabled,
           let range = activeRange,
           range.location != NSNotFound,
           range.length > 0,
           range.location >= 0,
           range.location + range.length <= nsText.length {
            mutable.addAttributes(
                [
                    .foregroundColor: UIColor(red: 0x1D / 255.0, green: 0x6B / 255.0, blue: 0xFF / 255.0, alpha: 1),
                    .backgroundColor: UIColor(red: 0x1D / 255.0, green: 0x6B / 255.0, blue: 0xFF / 255.0, alpha: 0.14)
                ],
                range: range
            )
        }
        return mutable
    }
    #endif
}

/// Thành phần hiển thị transcript luyện nghe trái-căn, giữ nguyên kiểu chữ xuyên suốt và chỉ đổi màu/nền phần đang phát.
public struct SynchronizedTranscriptTextView: View {
    public let text: String
    public let activeRange: NSRange?
    public let allowsTranscriptDisplay: Bool
    public let hasVerifiedTiming: Bool

    public init(
        text: String,
        activeRange: NSRange?,
        allowsTranscriptDisplay: Bool,
        hasVerifiedTiming: Bool
    ) {
        self.text = text
        self.activeRange = activeRange
        self.allowsTranscriptDisplay = allowsTranscriptDisplay
        self.hasVerifiedTiming = hasVerifiedTiming
    }

    public var body: some View {
        if allowsTranscriptDisplay {
            let attributed = SynchronizedTranscriptHighlighter.makeAttributedTranscript(
                text: text,
                activeRange: activeRange,
                isHighlightEnabled: allowsTranscriptDisplay && hasVerifiedTiming,
                baseForeground: Color(uiColor: .init { trait in
                    trait.userInterfaceStyle == .dark
                        ? UIColor(red: 0xF8 / 255.0, green: 0xFA / 255.0, blue: 0xFC / 255.0, alpha: 1)
                        : UIColor(red: 0x0F / 255.0, green: 0x17 / 255.0, blue: 0x2A / 255.0, alpha: 1)
                }),
                highlightForeground: Color(red: 0x15 / 255.0, green: 0x5E / 255.0, blue: 0xEF / 255.0),
                highlightBackground: Color(red: 0x1D / 255.0, green: 0x6B / 255.0, blue: 0xFF / 255.0).opacity(0.14)
            )
            Text(attributed)
                .lineSpacing(AppTypography.readingLineSpacing)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
