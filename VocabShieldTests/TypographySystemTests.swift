import Foundation
import Testing
import SwiftUI
import SwiftData
import CoreText
#if canImport(UIKit)
import UIKit
#endif
@testable import VocabShield

@Suite("V61.0 Scrollingo Typography (Montserrat Semibold + Noto Sans 400/500/600) & Icon System")
struct TypographySystemTests {

    private var repoRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func ctFontFromBundledFile(_ fileName: String, size: CGFloat = 18) throws -> CTFont {
        let url = repoRootURL
            .appendingPathComponent("VocabShield/Resources/Fonts")
            .appendingPathComponent(fileName)
        #expect(FileManager.default.fileExists(atPath: url.path), "Thiếu tệp font đóng gói: \(url.path)")
        let descs = try #require(CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])
        let desc = try #require(descs.first)
        return CTFontCreateWithFontDescriptor(desc, size, nil)
    }

    @Test("T01: Toàn bộ 30 vai trò chính và 3 vai trò con khớp đúng họ font, weight, cỡ nền và scale style (§2–§5)")
    func allThirtyRolesMatchSpecification() {
        let primary = TypographyRole.primaryThirtyRoles
        #expect(primary.count == 30)
        #expect(Set(primary).count == 30)
        #expect(TypographyRole.allCases.count == 33)

        // §2 Tiêu đề và nhận diện (Montserrat Semibold 600 + Noto Sans Regular 400)
        #expect(TypographyRole.brandIntroTitle.face == .montserratSemiBold)
        #expect(TypographyRole.brandIntroTitle.defaultPointSize == 32)
        #expect(TypographyRole.brandIntroTitle.relativeTo == .largeTitle)

        #expect(TypographyRole.screenTitle.face == .montserratSemiBold)
        #expect(TypographyRole.screenTitle.defaultPointSize == 28)
        #expect(TypographyRole.screenTitle.relativeTo == .title)

        #expect(TypographyRole.sectionHeading.face == .montserratSemiBold)
        #expect(TypographyRole.sectionHeading.defaultPointSize == 20)
        #expect(TypographyRole.sectionHeading.relativeTo == .title3)

        #expect(TypographyRole.cardTopicTitle.face == .montserratSemiBold)
        #expect(TypographyRole.cardTopicTitle.defaultPointSize == 18)
        #expect(TypographyRole.cardTopicTitle.relativeTo == .headline)

        #expect(TypographyRole.prominentMetric.face == .montserratSemiBold)
        #expect(TypographyRole.prominentMetric.defaultPointSize == 28)
        #expect(TypographyRole.prominentMetricDescription.face == .notoSansRegular)
        #expect(TypographyRole.prominentMetricDescription.defaultPointSize == 14)

        // §3 Màn hình học từ mới (Montserrat Semibold + Noto Sans 400/500/600)
        #expect(TypographyRole.studyCardPrimaryWord.face == .montserratSemiBold)
        #expect(TypographyRole.studyCardPrimaryWord.defaultPointSize == 32)
        #expect(TypographyRole.listVocabularyWord.face == .montserratSemiBold)
        #expect(TypographyRole.listVocabularyWord.defaultPointSize == 18)
        #expect(TypographyRole.ipaText.face == .notoSansRegular)
        #expect(TypographyRole.ipaText.defaultPointSize == 18)
        #expect(TypographyRole.partOfSpeech.face == .notoSansMedium)
        #expect(TypographyRole.partOfSpeech.defaultPointSize == 14)
        #expect(TypographyRole.primaryMeaning.face == .notoSansMedium)
        #expect(TypographyRole.primaryMeaning.defaultPointSize == 18)
        #expect(TypographyRole.usageExplanation.face == .notoSansRegular)
        #expect(TypographyRole.usageExplanation.defaultPointSize == 17)
        #expect(TypographyRole.exampleSentence.face == .notoSansRegular)
        #expect(TypographyRole.exampleSentence.defaultPointSize == 18)
        #expect(TypographyRole.exampleTargetWordHighlight.face == .notoSansSemiBold)
        #expect(TypographyRole.exampleTargetWordHighlight.defaultPointSize == 18)
        #expect(TypographyRole.exampleTranslation.face == .notoSansRegular)
        #expect(TypographyRole.exampleTranslation.defaultPointSize == 16)
        #expect(TypographyRole.relatedPhrase.face == .notoSansRegular)
        #expect(TypographyRole.relatedPhrase.defaultPointSize == 16)
        #expect(TypographyRole.relatedPhraseGroupTitle.face == .notoSansMedium)
        #expect(TypographyRole.relatedPhraseGroupTitle.defaultPointSize == 16)

        // §4 Luyện nghe và bài tập
        #expect(TypographyRole.listeningTitle.face == .montserratSemiBold)
        #expect(TypographyRole.listeningTitle.defaultPointSize == 24)
        #expect(TypographyRole.listeningTranscript.face == .notoSansRegular)
        #expect(TypographyRole.listeningTranscript.defaultPointSize == 18)
        #expect(TypographyRole.listeningActiveSegment.face == .notoSansRegular)
        #expect(TypographyRole.listeningActiveSegment.defaultPointSize == 18)
        #expect(TypographyRole.listeningTranslation.face == .notoSansRegular)
        #expect(TypographyRole.listeningTranslation.defaultPointSize == 16)
        #expect(TypographyRole.exerciseQuestionPrompt.face == .notoSansMedium)
        #expect(TypographyRole.exerciseQuestionPrompt.defaultPointSize == 18)
        #expect(TypographyRole.exerciseAnswerOption.face == .notoSansRegular)
        #expect(TypographyRole.exerciseAnswerOption.defaultPointSize == 17)
        #expect(TypographyRole.postAnswerExplanation.face == .notoSansRegular)
        #expect(TypographyRole.postAnswerExplanation.defaultPointSize == 17)
        #expect(TypographyRole.playbackClock.face == .notoSansMedium)
        #expect(TypographyRole.playbackClock.defaultPointSize == 14)
        #expect(TypographyRole.playbackClock.usesMonospacedDigits == true)
        #expect(TypographyRole.playbackSpeedLabel.face == .notoSansMedium)
        #expect(TypographyRole.playbackSpeedLabel.defaultPointSize == 14)

        // §5 Nút, biểu mẫu và thông tin phụ
        #expect(TypographyRole.primaryButton.face == .notoSansSemiBold)
        #expect(TypographyRole.primaryButton.defaultPointSize == 17)
        #expect(TypographyRole.secondaryButton.face == .notoSansMedium)
        #expect(TypographyRole.secondaryButton.defaultPointSize == 16)
        #expect(TypographyRole.textInputAndSearch.face == .notoSansRegular)
        #expect(TypographyRole.textInputAndSearch.defaultPointSize == 17)
        #expect(TypographyRole.settingsLabel.face == .notoSansMedium)
        #expect(TypographyRole.settingsLabel.defaultPointSize == 16)
        #expect(TypographyRole.settingsDescription.face == .notoSansRegular)
        #expect(TypographyRole.settingsDescription.defaultPointSize == 14)
        #expect(TypographyRole.metadataLabel.face == .notoSansMedium)
        #expect(TypographyRole.metadataLabel.defaultPointSize == 14)
        #expect(TypographyRole.errorOrEmptyState.face == .notoSansRegular)
        #expect(TypographyRole.errorOrEmptyState.defaultPointSize == 16)

        // Đảm bảo không gán toàn bộ thành phần về cùng một text style Dynamic Type
        let distinctTextStyles = Set(primary.map(\.relativeTo))
        #expect(distinctTextStyles.count >= 8)
    }

    @Test("T02: Nạp font thực tế trong runtime, khai báo UIAppFonts cho App & Widget Extension và giữ đủ tệp giấy phép OFL")
    func runtimeFontsLoadWithoutSystemFallbackAndLicensesExist() throws {
        let loadedNames = AppTypography.registerBundledFontsIfNeeded()
        for face in ScrollingoFontFace.allCases {
            #expect(loadedNames.contains(face.postScriptName), "Chưa nạp được font \(face.postScriptName)")
            #if canImport(UIKit)
            let uiFont = try #require(UIFont(name: face.postScriptName, size: 18))
            #expect(uiFont.fontName == face.postScriptName)
            #expect(uiFont.familyName == face.expectedFamilyName)
            #expect(!uiFont.familyName.lowercased().contains("sfui"))
            #endif

            let licenseURL = repoRootURL
                .appendingPathComponent("VocabShield/Resources/Fonts")
                .appendingPathComponent(face.licenseFileName)
            #expect(FileManager.default.fileExists(atPath: licenseURL.path))
            let licenseText = try String(contentsOf: licenseURL, encoding: .utf8)
            #expect(licenseText.contains("SIL OPEN FONT LICENSE"))
        }

        // Kiểm tra UIAppFonts trong Info.plist của app chính và ScrollingoWidgetExtension
        for relPath in ["VocabShield/Info.plist", "VocabShield/Extensions/ScrollingoWidgetExtension/Info.plist"] {
            let plistURL = repoRootURL.appendingPathComponent(relPath)
            let data = try Data(contentsOf: plistURL)
            let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
            let appFonts = try #require(plist["UIAppFonts"] as? [String])
            for face in ScrollingoFontFace.allCases {
                #expect(appFonts.contains(face.resourceFileName), "\(relPath) thiếu \(face.resourceFileName)")
            }
        }
    }

    @Test("T03: Từ/cụm từ dài và giải thích đầy đủ được bảo toàn, không tự cắt bằng dấu ba chấm hay đổi chính tả")
    func longWordsAndMeaningsNeverMutatedOrTruncated() {
        let longPhrase = "take responsibility for long-term environmental consequences"
        let ipa = "/ˌteɪk rɪˌspɒn.səˈbɪl.ə.ti fɔːr ˈlɔːŋ.tɜːm ɪnˌvaɪ.rənˈmen.təl ˈkɒn.sɪ.kwən.sɪz/"
        let word = VocabularyWord(
            word: longPhrase,
            partOfSpeech: "phrase",
            ipa: ipa,
            vietnameseMeaning: "chịu trách nhiệm cho những hệ quả môi trường dài hạn",
            exampleSentence: "Governments must take responsibility for long-term environmental consequences.",
            exampleTranslation: "Chính phủ phải chịu trách nhiệm cho những hệ quả môi trường dài hạn."
        )
        #expect(word.word == longPhrase)
        #expect(IPAFormatter.preserveSourceIPA(ipa, includeSlashes: true) == ipa)
        #expect(IPAFormatter.preserveSourceIPA("/ˈREK.əɡ.naɪz/", includeSlashes: true) == "/ˈREK.əɡ.naɪz/")
    }

    @Test("T04: CoreText xác minh Montserrat & Noto Sans phủ 100% tiếng Việt có dấu và toàn bộ ký tự IPA dữ liệu thật (0 glyph thiếu)")
    func coreTextCoversAllVietnameseAndLexiconIPAWithoutNotdef() throws {
        let vietnameseSample = "ĂÂĐÊÔƠƯăâđêôơư ÁÀẢÃẠ ẮẰẲẴẶ ẤẦẨẪẬ ÉÈẺẼẸ ẾỀỂỄỆ ÍÌỈĨỊ ÓÒỎÕỌ ỐỒỔỖỘ ỚỜỞỠỢ ÚÙỦŨỤ ỨỪỬỮỰ ÝỲỶỸỴ áàảãạ ắằẳẵặ ấầẩẫậ éèẻẽẹ ếềểễệ íìỉĩị óòỏõọ ốồổỗộ ớờởỡợ úùủũụ ứừửữự ýỳỷỹỵ"

        for face in ScrollingoFontFace.allCases {
            let ctFont = try ctFontFromBundledFile(face.resourceFileName, size: 18)
            var utf16 = Array(vietnameseSample.utf16)
            var glyphs = [CGGlyph](repeating: 0, count: utf16.count)
            let ok = CTFontGetGlyphsForCharacters(ctFont, &utf16, &glyphs, utf16.count)
            #expect(ok, "\(face.postScriptName) thiếu glyph tiếng Việt")
            for idx in 0..<utf16.count where utf16[idx] != 0x20 {
                #expect(glyphs[idx] != 0, "\(face.postScriptName) có .notdef tại UTF-16 index \(idx)")
            }
        }

        // Kiểm tra chính các tệp Noto Sans với 100% scalar IPA trong verified_ipa_lexicon.json (NSDataAsset VerifiedIPALexicon)
        let assetData = NSDataAsset(name: "VerifiedIPALexicon", bundle: .main)?.data
            ?? NSDataAsset(name: "VerifiedIPALexicon", bundle: Bundle(for: AudioService.self))?.data
        let data: Data
        if let assetData {
            data = assetData
        } else {
            let fallbackURL = repoRootURL.appendingPathComponent("VocabShield/Assets.xcassets/VerifiedIPALexicon.dataset/verified_ipa_lexicon.json")
            #expect(FileManager.default.fileExists(atPath: fallbackURL.path))
            data = try Data(contentsOf: fallbackURL)
        }
        let rawMap = try JSONDecoder().decode([String: [String]].self, from: data)
        var allIPAScalars = Set<UnicodeScalar>()
        for (_, pair) in rawMap {
            for value in pair.prefix(2) {
                for scalar in value.unicodeScalars where !scalar.properties.isWhitespace {
                    allIPAScalars.insert(scalar)
                }
            }
        }
        #expect(allIPAScalars.count >= 45)

        for face in [ScrollingoFontFace.notoSansRegular, .notoSansMedium, .notoSansSemiBold] {
            let ctFont = try ctFontFromBundledFile(face.resourceFileName, size: 18)
            for scalar in allIPAScalars {
                var chars = Array(String(scalar).utf16)
                var glyphs = [CGGlyph](repeating: 0, count: chars.count)
                let covered = CTFontGetGlyphsForCharacters(ctFont, &chars, &glyphs, chars.count)
                #expect(covered && glyphs.allSatisfy { $0 != 0 }, "\(face.postScriptName) thiếu glyph IPA U+\(String(scalar.value, radix: 16, uppercase: true)) (\(scalar))")
            }
        }
    }

    @Test("T05: Dynamic Type scale đồng bộ từ Default lên Accessibility và không tràn ngang ở 375pt")
    @MainActor
    func dynamicTypeScalesAndFitsWithoutOverflow() throws {
        #if canImport(UIKit)
        _ = AppTypography.registerBundledFontsIfNeeded()
        let defaultTrait = UITraitCollection(preferredContentSizeCategory: .large)
        let axTrait = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)

        for role in TypographyRole.primaryThirtyRoles {
            let normalFont = try #require(AppTypography.scaledUIFont(role, compatibleWith: defaultTrait))
            let axFont = try #require(AppTypography.scaledUIFont(role, compatibleWith: axTrait))
            #expect(axFont.pointSize > normalFont.pointSize, "Role \(role.rawValue) không scale lên ở Accessibility")
        }

        // Kiểm tra render màn hình Học từ mới & Trang chủ ở khung hẹp 375pt với Accessibility ExtraLarge
        let sampleWord = VocabularyWord(
            word: "international collaboration",
            partOfSpeech: "noun",
            ipa: "/ˌɪn.tərˈnæʃ.ən.əl kəˌlæb.əˈreɪ.ʃən/",
            vietnameseMeaning: "sự hợp tác quốc tế bền vững giữa các tổ chức",
            exampleSentence: "International collaboration strengthens climate resilience.",
            exampleTranslation: "Sự hợp tác quốc tế giúp tăng cường khả năng chống chịu biến đổi khí hậu."
        )
        let view = NewWordFamiliarizationView(
            word: sampleWord,
            currentStep: 0,
            totalSteps: 5,
            audioService: AudioService.shared,
            onClose: {},
            onContinue: {},
            onAlreadyKnow: {}
        )
        .environment(\.dynamicTypeSize, .accessibility3)

        let host = UIHostingController(rootView: view)
        host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 812)
        host.view.layoutIfNeeded()
        let fitting = host.sizeThatFits(in: CGSize(width: 375, height: 1400))
        #expect(fitting.width <= 375.5)
        #endif
    }

    @Test("T06: Đánh dấu transcript đang phát giữ nguyên font, size, weight và vị trí ngắt dòng (0 reflow)")
    func synchronizedTranscriptHighlightPreservesExactTypographyAndLineBreaks() throws {
        #if canImport(UIKit)
        let transcript = "Consistent daily exposure to authentic English sentences helps learners internalize natural collocations without feeling overwhelmed."
        let baseNS = SynchronizedTranscriptHighlighter.makeUIKitAttributedTranscript(
            text: transcript,
            activeRange: nil,
            isHighlightEnabled: false
        )
        let midWordRange = (transcript as NSString).range(of: "internalize")
        let highlightedNS = SynchronizedTranscriptHighlighter.makeUIKitAttributedTranscript(
            text: transcript,
            activeRange: midWordRange,
            isHighlightEnabled: true
        )

        #expect(baseNS.string == highlightedNS.string)

        // Kiểm tra cùng 1 UIFont xuyên suốt mọi run (NotoSans-Regular 18 pt)
        var baseFonts = Set<String>()
        baseNS.enumerateAttribute(.font, in: NSRange(location: 0, length: baseNS.length)) { val, _, _ in
            if let f = val as? UIFont { baseFonts.insert("\(f.fontName)|\(f.pointSize)") }
        }
        var highlightedFonts = Set<String>()
        highlightedNS.enumerateAttribute(.font, in: NSRange(location: 0, length: highlightedNS.length)) { val, _, _ in
            if let f = val as? UIFont { highlightedFonts.insert("\(f.fontName)|\(f.pointSize)") }
        }
        #expect(baseFonts == highlightedFonts)
        #expect(baseFonts.count == 1)

        // Kiểm tra CTTypesetter ra cùng chỉ số ngắt dòng ở cột rộng 320pt
        func lineBreakStarts(for attr: NSAttributedString, width: CGFloat) -> [CFIndex] {
            let typesetter = CTTypesetterCreateWithAttributedString(attr)
            var idx: CFIndex = 0
            var starts: [CFIndex] = []
            while idx < attr.length {
                starts.append(idx)
                let count = CTTypesetterSuggestLineBreak(typesetter, idx, Double(width))
                if count <= 0 { break }
                idx += count
            }
            return starts
        }

        let baseBreaks = lineBreakStarts(for: baseNS, width: 320)
        let hlBreaks = lineBreakStarts(for: highlightedNS, width: 320)
        #expect(baseBreaks == hlBreaks)
        #expect(baseBreaks.count >= 2)

        // Kiểm tra tắt highlight khi chưa có mốc thời gian hoặc không cho phép hiện transcript
        let suppressedAttr = SynchronizedTranscriptHighlighter.makeAttributedTranscript(
            text: transcript,
            activeRange: midWordRange,
            isHighlightEnabled: false,
            baseForeground: .primary,
            highlightForeground: .blue,
            highlightBackground: .blue.opacity(0.15)
        )
        let activeRunColors = suppressedAttr.runs.compactMap(\.backgroundColor)
        #expect(activeRunColors.isEmpty)
        #endif
    }

    @Test("T07: Đồng hồ phát dùng Noto Sans Medium 14 pt chữ số cố định giữ độ rộng bất biến khi đổi giây và phút")
    func playbackClockTabularDigitsKeepConstantAdvanceWidth() throws {
        #if canImport(UIKit)
        let clockFont = try #require(
            AppTypography.scaledUIFont(.playbackClock, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        )
        #expect(clockFont.fontName == ScrollingoFontFace.notoSansMedium.postScriptName)

        let samples = ["00:00", "00:04", "00:09", "00:18", "00:59", "01:11", "09:48", "12:35"]
        let widths = samples.map { text -> CGFloat in
            let attr = NSAttributedString(string: text, attributes: [.font: clockFont])
            return attr.size().width
        }
        let minW = try #require(widths.min())
        let maxW = try #require(widths.max())
        #expect(abs(maxW - minW) < 0.05, "Độ rộng đồng hồ xê dịch \(maxW - minW) pt: \(widths)")
        #expect(AudioService.formatPlaybackClock(0) == "00:00")
        #expect(AudioService.formatPlaybackClock(68) == "01:08")
        #endif
    }

    @Test("T08: Chữ chính và chữ phụ giữ độ tương phản WCAG >= 4.5:1 trên cả Light Mode và Dark Mode")
    func lightAndDarkModeTextColorsMeetContrastThreshold() throws {
        #if canImport(UIKit)
        func relativeLuminance(_ color: UIColor) -> CGFloat {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.getRed(&r, green: &g, blue: &b, alpha: &a)
            func lin(_ c: CGFloat) -> CGFloat {
                c <= 0.03928 ? (c / 12.92) : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        }
        func contrastRatio(_ fg: UIColor, _ bg: UIColor) -> CGFloat {
            let l1 = relativeLuminance(fg)
            let l2 = relativeLuminance(bg)
            return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
        }

        for style in [UIUserInterfaceStyle.light, .dark] {
            let trait = UITraitCollection(userInterfaceStyle: style)
            let surface = UIColor(Theme.Colors.surface).resolvedColor(with: trait)
            let primary = UIColor(Theme.Colors.adaptivePrimaryText).resolvedColor(with: trait)
            let secondary = UIColor(Theme.Colors.adaptiveSecondaryText).resolvedColor(with: trait)

            #expect(contrastRatio(primary, surface) >= 7.0)
            #expect(contrastRatio(secondary, surface) >= 4.5)
        }
        #endif
    }

    @Test("T09: Bộ icon 2.5D ScrollingoIcons hiển thị hợp lệ và Shield hệ thống giữ nguyên mặc định")
    @MainActor
    func systemManagedShieldAndVectorIconsRenderCleanly() {
        let content = ShieldConfigurationService.shared.makeShieldContent(
            appName: "TikTok",
            remainingEmergencyUses: 2
        )
        #expect(!content.title.isEmpty)
        #expect(!content.subtitle.isEmpty)
        #expect(ScrollingoVectorGlyph.supportsGlyph("flame.fill"))
        #expect(ScrollingoVectorGlyph.supportsGlyph("shield.checkered"))
        #expect(ScrollingoVectorGlyph.supportsGlyph("speaker.wave.2.fill"))
        let tabHost = UIHostingController(rootView: HStack {
            ScrollingoTabIcon(tabKind: .home, isSelected: true)
            ScrollingoTabIcon(tabKind: .practice, isSelected: false)
            ScrollingoMemoryStageIcon(stage: 0)
            ScrollingoPracticeSkillBadge(kind: .speaking)
            ScrollingoFlameIcon(isFrozen: false)
            ScrollingoTargetIcon(isCompleted: true)
            ScrollingoSpeakerIcon(isSpeaking: true)
        })
        let fit = tabHost.sizeThatFits(in: CGSize(width: 375, height: 120))
        #expect(fit.width > 0 && fit.height > 0)
    }

    @Test("T10: IPA và transcript vẫn bị ẩn hoàn toàn trước khi trả lời trong bài kiểm tra nghe & tự nhớ")
    func ipaAndTranscriptRemainHiddenBeforeSubmission() {
        let hiddenModes: [ContextualExerciseMode] = [
            .listeningChooseWord,
            .listeningChooseMeaning,
            .listeningSentenceChooseWord,
            .listeningDictation,
            .recallTyping,
            .recallCloze,
            .quickRecall
        ]
        for mode in hiddenModes {
            #expect(mode.hidesTargetAndIPABeforeSubmit == true)
        }

        #expect(QuizSessionState.answering.isShowingFeedback == false)
        #expect(QuizSessionState.checking.isShowingFeedback == false)
        #expect(QuizSessionState.correct.isShowingFeedback == true)
        #expect(QuizSessionState.incorrect.isShowingFeedback == true)
    }

    @Test("T11: 100% biểu tượng Bộ từ, Kỹ năng, Chặng học & Thao tác UI được vẽ bằng vector 2.5D và không còn font .system(.rounded) rải rác")
    func allCollectionSkillStageAndUIIconsUseVectorGlyphsWithoutRoundedSystemFont() throws {
        var requiredKeys: [String] = []
        requiredKeys.append(contentsOf: VocabularySkillKind.allCases.map(\.iconName))
        requiredKeys.append(contentsOf: LearningStageType.allCases.map(\.iconName))
        requiredKeys.append(contentsOf: ScrollingoAvatarPreset.allCases.map(\.symbolName))
        requiredKeys.append(contentsOf: [
            // Default Topics (DatabaseService) & Extra Catalog (SampleVocabularySeeder)
            "sun.max.fill", "briefcase.fill", "laptopcomputer", "graduationcap.fill",
            "heart.fill", "airplane", "bubble.left.and.bubble.right.fill",
            "chart.line.uptrend.xyaxis", "building.2.fill", "star.circle.fill", "doc.text.fill",
            // 25 ForumFlash Collection Icons
            "building.2.crop.circle.fill", "scalemass.fill", "theatermasks.fill",
            "chart.pie.fill", "bolt.circle.fill", "leaf.circle.fill", "person.3.fill",
            "figure.2.and.child.holdinghands", "fork.knife.circle.fill", "globe.americas.fill",
            "building.columns.fill", "heart.text.square.fill", "house.and.flag.fill",
            "text.bubble.fill", "megaphone.fill", "water.waves", "banknote.fill",
            "figure.walk.motion", "atom", "figure.run.circle.fill", "cpu.fill",
            "airplane.circle.fill", "tram.fill", "books.vertical.fill",
            // Collection icon picker & UI inline controls
            "globe.asia.australia.fill", "tortoise.fill", "hare.fill",
            "backward.fill", "forward.fill", "pause.fill", "play.fill",
            "arrow.left", "arrow.right", "arrow.uturn.backward", "chevron.left", "chevron.right",
            "sparkle.magnifyingglass", "line.3.horizontal.decrease.circle", "slider.horizontal.3",
            "gearshape.fill", "house.fill", "cat.fill", "clock.fill", "checklist", "gift.fill"
        ])

        for key in requiredKeys {
            #expect(ScrollingoVectorGlyph.supportsGlyph(key), "Thiếu vector 2.5D cho biểu tượng '\(key)'")
        }

        // Quét toàn bộ SwiftUI DesignSystem / Navigation / Features / WidgetExtension:
        // Không còn font .rounded hệ thống trong thành phần UI do app thiết kế.
        let directoriesToCheck = [
            "VocabShield/DesignSystem",
            "VocabShield/Navigation",
            "VocabShield/Features",
            "VocabShield/Extensions/ScrollingoWidgetExtension"
        ]
        for relDir in directoriesToCheck {
            let dirURL = repoRootURL.appendingPathComponent(relDir)
            guard let enumerator = FileManager.default.enumerator(at: dirURL, includingPropertiesForKeys: nil) else {
                Issue.record("Không duyệt được thư mục \(relDir)")
                continue
            }
            for case let fileURL as URL in enumerator where fileURL.pathExtension == "swift" {
                let source = try String(contentsOf: fileURL, encoding: .utf8)
                #expect(!source.contains("design: .rounded"), "Vẫn còn 'design: .rounded' tại \(fileURL.lastPathComponent)")
            }
        }
    }

    @Test("T12: Không còn font SF Pro (.caption/.subheadline/.footnote/.system) trong UI tự thiết kế, và Preset Avatar + 20 symbol minh họa render vector 2.5D sạch")
    func zeroRawSystemFontsAndCompletePresetStickerVectorIcons() throws {
        let disallowedFontRegex = try NSRegularExpression(
            pattern: #"\.font\(\s*\.(caption2|caption|footnote|subheadline|callout|body|headline|title3|title2|title|largeTitle|system)\b"#
        )
        let uiDirectories = [
            "VocabShield/DesignSystem",
            "VocabShield/Navigation",
            "VocabShield/Features",
            "VocabShield/Services/Vocabulary"
        ]
        for relDir in uiDirectories {
            let dirURL = repoRootURL.appendingPathComponent(relDir)
            guard let enumerator = FileManager.default.enumerator(at: dirURL, includingPropertiesForKeys: nil) else {
                Issue.record("Không duyệt được thư mục \(relDir)")
                continue
            }
            for case let fileURL as URL in enumerator where fileURL.pathExtension == "swift" {
                let source = try String(contentsOf: fileURL, encoding: .utf8)
                let nsRange = NSRange(source.startIndex..<source.endIndex, in: source)
                let matchCount = disallowedFontRegex.numberOfMatches(in: source, range: nsRange)
                #expect(matchCount == 0, "Còn \(matchCount) lời gọi font SF Pro thô tại \(fileURL.lastPathComponent)")
            }
        }

        // Dynamic Island compactLeading / minimal giữ imageScale(.small) chuẩn hệ thống và không còn .font(.system(...))
        let widgetURL = repoRootURL.appendingPathComponent("VocabShield/Extensions/ScrollingoWidgetExtension/ScrollingoWidgetBundle.swift")
        let widgetSource = try String(contentsOf: widgetURL, encoding: .utf8)
        let widgetRange = NSRange(widgetSource.startIndex..<widgetSource.endIndex, in: widgetSource)
        #expect(disallowedFontRegex.numberOfMatches(in: widgetSource, range: widgetRange) == 0)

        // Preset Avatar không dùng UIImage(systemName:)
        let avatarStorageURL = repoRootURL.appendingPathComponent("VocabShield/Services/Persistence/AvatarStorageService.swift")
        let avatarSource = try String(contentsOf: avatarStorageURL, encoding: .utf8)
        #expect(!avatarSource.contains("UIImage(systemName:"))

        #if canImport(UIKit)
        for preset in ScrollingoAvatarPreset.allCases {
            let rendered = AvatarStorageService.renderPresetAvatarImage(preset, size: 128)
            #expect(rendered.size == CGSize(width: 128, height: 128))
        }
        #endif

        // Kiểm tra đủ 20 mã biểu tượng minh họa/fallback mới bổ sung
        let illustrationSymbols = [
            "wind", "waveform.circle.fill",
            "calendar.badge.checkmark", "calendar.circle.fill", "ticket.fill", "stopwatch.fill",
            "car.fill", "parkingsign.circle.fill",
            "doc.plaintext.fill", "square.and.arrow.up.fill",
            "dollarsign.circle.fill", "rosette", "flag.fill", "sportscourt.fill",
            "leaf.fill", "tree.fill",
            "paintbrush.fill", "pencil.and.ruler.fill", "swatchpalette.fill",
            "person.2.fill"
        ]
        for key in illustrationSymbols {
            #expect(ScrollingoVectorGlyph.supportsGlyph(key), "Thiếu vector 2.5D cho biểu tượng minh họa '\(key)'")
        }
    }

    @Test("T13: Tua âm thanh mượt liên tục (không nhảy theo từng từ), Pause giữ vị trí, đủ 6 tốc độ 0.5x–2.0x và vừa khung 375pt Accessibility")
    @MainActor
    func smoothSampleAccurateScrubbingAndSixSpeedsWorkWithoutReflow() throws {
        // 1. Đủ đúng 6 tốc độ chuẩn 0.5 / 0.75 / 1.0 / 1.25 / 1.5 / 2.0
        #expect(AudioPlaybackSpeed.allCases.map(\.rawValue) == [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
        #expect(AudioPlaybackSpeed.allCases.map(\.displayLabel) == ["0,5×", "0,75×", "1×", "1,25×", "1,5×", "2×"])

        let audio = AudioService()
        audio.setPlaybackSpeed(.x1_0)
        defer {
            audio.setPlaybackSpeed(.x1_0)
            audio.stop()
        }
        let text = "International collaboration strengthens climate resilience."
        let syntheticClip = AudioService.makeSyntheticSpeechClip(text: text, durationSeconds: 4.0)
        audio.installRenderedClipForTesting(syntheticClip, accent: .us)

        // 2. Hai vị trí liên tiếp nằm GIỮA cùng một từ dài "International" -> phải giữ nguyên mili-giây chính xác, không kéo về 0.00s
        audio.seekActivePlayback(toProgress: 0.11)
        #expect(abs(audio.playbackElapsedSeconds - 0.44) < 0.025)
        #expect(abs(audio.timeline.progress - 0.11) < 0.005)
        #expect(audio.isPaused == true)

        audio.seekActivePlayback(toProgress: 0.21)
        #expect(abs(audio.playbackElapsedSeconds - 0.84) < 0.025)
        #expect(abs(audio.timeline.progress - 0.21) < 0.005)

        // 3. Pause giữ nguyên vị trí & đổi đủ 6 tốc độ liên tục không mất vị trí
        audio.pauseActivePlayback()
        #expect(audio.isSpeaking == false)
        #expect(audio.isPaused == true)
        #expect(audio.playbackElapsedSeconds > 0.7)

        for speed in AudioPlaybackSpeed.allCases {
            audio.setPlaybackSpeed(speed)
            #expect(abs(audio.activeSpeechRateMultiplier - speed.rawValue) < 0.001)
            #expect(abs(audio.timeline.progress - 0.21) < 0.01)
        }
        audio.setPlaybackSpeed(.x1_0)

        // 4. Layout trình phát 6 tốc độ + scrubber mượt không tràn ngang ở 375pt kể cả Accessibility3
        #if canImport(UIKit)
        for dySize in [DynamicTypeSize.large, DynamicTypeSize.accessibility3] {
            let speedBinding = Binding<AudioPlaybackSpeed>(get: { .x1_25 }, set: { _ in })
            let card = SeekableAudioPlayerControlCard(
                listeningTitle: "Nghe câu ví dụ",
                transcriptText: text,
                translationText: "Sự hợp tác quốc tế giúp tăng cường khả năng chống chịu biến đổi khí hậu.",
                allowsTranscriptDisplay: true,
                accent: .us,
                playbackSpeed: speedBinding,
                audioService: audio,
                onTogglePlayPause: {},
                onSeekProgress: { _ in }
            )
            .environment(\.dynamicTypeSize, dySize)

            let host = UIHostingController(rootView: card)
            host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 812)
            host.view.layoutIfNeeded()
            let fit = host.sizeThatFits(in: CGSize(width: 375, height: 1400))
            #expect(fit.width <= 375.5, "Tràn ngang tại \(dySize): \(fit.width)")
        }
        #endif
    }
}
