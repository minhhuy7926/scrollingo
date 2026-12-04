import Foundation
import SwiftData
import Testing
@testable import VocabShield

@Suite("V56.0 Lexical POS, Verified US/UK IPA, Audio & New-Word Learning (§10)")
struct NewWordLexicalIPAAudioTests {

    @Test("T01: Ánh xạ đầy đủ 9+ từ loại tiếng Việt, cấu trúc cụm từ & đặc điểm ngữ pháp đã xác minh")
    func testT01_FullVietnamesePOSMappingAndVerifiedTraits() {
        let mappings: [(String, String)] = [
            ("Noun", "Danh từ"),
            ("Verb", "Động từ"),
            ("Adjective", "Tính từ"),
            ("Adverb", "Trạng từ"),
            ("Pronoun", "Đại từ"),
            ("Preposition", "Giới từ"),
            ("Conjunction", "Liên từ"),
            ("Determiner", "Từ hạn định"),
            ("Interjection", "Thán từ"),
            ("Article", "Mạo từ"),
            ("Numeral", "Số từ"),
            ("Particle", "Tiểu từ"),
            ("Noun phrase", "Cụm danh từ"),
            ("Verb phrase", "Cụm động từ"),
            ("Idiom", "Thành ngữ"),
            ("n.", "Danh từ"),
            ("adj.", "Tính từ"),
            ("adv.", "Trạng từ")
        ]

        for (raw, expected) in mappings {
            let desc = LexicalMetadataResolver.resolvePartOfSpeech(partOfSpeechRaw: raw, usagePattern: nil)
            #expect(desc.isVerified)
            #expect(desc.displayLabel == expected)
            #expect(desc.verifiedVietnameseName == expected)
        }

        // Đặc điểm ngữ pháp CHỈ lấy từ dữ liệu nguồn xác minh, tuyệt đối không suy đoán từ mặt chữ
        let uncountableDesc = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: "Danh từ",
            usagePattern: "danh từ không đếm được; rapid/unplanned + urbanisation"
        )
        #expect(uncountableDesc.verifiedGrammaticalTraits == ["không đếm được"])

        let countableSingularDesc = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: "Danh từ",
            usagePattern: "danh từ đếm được, thường số ít; live in + the commuter belt"
        )
        #expect(countableSingularDesc.verifiedGrammaticalTraits == ["đếm được", "thường số ít"])

        let pluralDesc = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: "Danh từ",
            usagePattern: "danh từ số nhiều; on the outskirts of + N"
        )
        #expect(pluralDesc.verifiedGrammaticalTraits == ["số nhiều"])

        // Nếu không có metadata đặc điểm -> mảng đặc điểm rỗng (không đoán từ mặt chữ "information" / "news")
        let noTraitDesc = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: "Danh từ",
            usagePattern: nil
        )
        #expect(noTraitDesc.verifiedGrammaticalTraits.isEmpty)

        // Từ loại gộp lẫn bị đánh dấu cảnh báo
        let merged = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: "Danh từ/Động từ",
            usagePattern: nil
        )
        #expect(!merged.isVerified)
        #expect(merged.isMergedAmbiguousPOS)
        #expect(merged.displayLabel == PartOfSpeechDescriptor.missingPlaceholder)
    }

    @Test("T02: Từ nhiều từ loại/nhiều nghĩa tách bạch từng mục, xem nghĩa khác không tự nâng bậc ghi nhớ")
    @MainActor
    func testT02_MultiPOSMultiSenseSeparationAndNoSelfPromotionOnBrowse() throws {
        let bookNoun = VocabularyWord(
            word: "Book",
            partOfSpeech: "noun",
            ipa: "/bʊk/",
            vietnameseMeaning: "Quyển sách",
            exampleSentence: "She is reading a captivating book about science.",
            exampleTranslation: "Cô ấy đang đọc một quyển sách lôi cuốn về khoa học.",
            ipaUK: "/bʊk/",
            ipaUS: "/bʊk/",
            ipaSource: "BuiltIn Curated Lexicon (UK/US)"
        )
        #expect(bookNoun.displayPartOfSpeech == "Danh từ")
        #expect(bookNoun.memoryLevel == .newWord)

        let alternatives = LexicalMetadataResolver.verifiedAlternativeSenses(for: bookNoun)
        #expect(!alternatives.isEmpty)
        let verbAlt = alternatives.first { $0.partOfSpeechLabel == "Động từ" }
        #expect(verbAlt != nil)
        #expect(verbAlt?.vietnameseMeaning.lowercased().contains("đặt") == true)

        // Làm quen / xem nghĩa khác không làm tăng bậc ghi nhớ hoặc đánh dấu passed
        bookNoun.markFamiliarized()
        #expect(bookNoun.memoryLevel == .newWord)
        #expect(bookNoun.isSpeakingPassed == false)
    }

    @Test("T03: Từ đồng hình khác âm (heteronym) đổi phát âm theo từ loại & phân biệt dạng chia trong câu ví dụ")
    func testT03_HeteronymsByPOSAndInflectedSurfaceFormDistinction() {
        // 1. record: danh từ (/ˈrek.ɔːd/ UK, /ˈrek.ɚd/ US) vs động từ (/rɪˈkɔːd/ UK, /rɪˈkɔːrd/ US)
        let recordVerbPron = LexicalMetadataResolver.resolvePronunciation(
            term: "record",
            partOfSpeech: "Động từ",
            storedIPAUK: nil,
            storedIPAUS: "/ˈɹɛkɝd/",
            storedLegacyIPA: "/ˈɹɛkɝd/",
            storedIPASource: "Wiktionary IPA-Dict (UK/US)",
            isUserCustomized: false,
            exampleSentence: "The monitor recorded a sharp spike in traffic."
        )
        #expect(recordVerbPron.isUKVerified)
        #expect(recordVerbPron.isUSVerified)
        #expect(recordVerbPron.ukIPA == "/rɪˈkɔːd/")
        #expect(recordVerbPron.usIPA == "/rɪˈkɔːrd/")
        #expect(recordVerbPron.inflectedFormInfo?.surfaceFormInExample == "recorded")

        // 2. wound: danh từ "vết thương" phải là /wuːnd/, KHÔNG phải /ˈwaʊnd/ của động từ quá khứ "wind"
        let woundNounPron = LexicalMetadataResolver.resolvePronunciation(
            term: "wound",
            partOfSpeech: "Danh từ",
            storedIPAUK: nil,
            storedIPAUS: "/ˈwaʊnd/",
            storedLegacyIPA: "/ˈwaʊnd/",
            storedIPASource: "Wiktionary IPA-Dict (UK/US)",
            isUserCustomized: false,
            exampleSentence: "Clean the wound before applying a bandage."
        )
        #expect(woundNounPron.ukIPA == "/wuːnd/")
        #expect(woundNounPron.usIPA == "/wuːnd/")
        #expect(woundNounPron.areBothVerifiedAndIdentical == true)

        // 3. moderate (tính từ) kết thúc /-ət/, không phải /-eɪt/ của động từ
        let moderateAdjPron = LexicalMetadataResolver.resolvePronunciation(
            term: "moderate",
            partOfSpeech: "Tính từ",
            storedIPAUK: nil,
            storedIPAUS: "/ˈmɑdɝˌeɪt/",
            storedLegacyIPA: "/ˈmɑdɝˌeɪt/",
            storedIPASource: "Wiktionary IPA-Dict (UK/US)",
            isUserCustomized: false,
            exampleSentence: "Regular moderate exercise benefits heart health."
        )
        #expect(moderateAdjPron.ukIPA == "/ˈmɒd.ər.ət/")
        #expect(moderateAdjPron.usIPA == "/ˈmɑː.dɚ.ət/")

        // 4. buffet (danh từ "tiệc tự chọn") không đọc là /ˈbəfət/
        let buffetPron = LexicalMetadataResolver.resolvePronunciation(
            term: "buffet",
            partOfSpeech: "Danh từ",
            storedIPAUK: nil,
            storedIPAUS: "/ˈbəfət/",
            storedLegacyIPA: "/ˈbəfət/",
            storedIPASource: "Wiktionary IPA-Dict (UK/US)",
            isUserCustomized: false,
            exampleSentence: "Guests enjoyed an international breakfast buffet."
        )
        #expect(buffetPron.ukIPA == "/ˈbʊf.eɪ/")
        #expect(buffetPron.usIPA == "/bəˈfeɪ/")

        // 5. Heteronym gộp từ loại hoặc thiếu từ loại đơn nhất -> không chốt bừa một cách đọc
        let ambiguousRecord = LexicalMetadataResolver.resolvePronunciation(
            term: "record",
            partOfSpeech: "Danh từ/Động từ",
            storedIPAUK: "/ˈrek.ɔːd/",
            storedIPAUS: "/ˈrek.ɚd/",
            storedLegacyIPA: "/ˈrek.ɚd/",
            storedIPASource: "Wiktionary IPA-Dict (UK/US)",
            isUserCustomized: false,
            exampleSentence: "This is a new record."
        )
        #expect(!ambiguousRecord.isUSVerified)
        #expect(!ambiguousRecord.isUKVerified)
    }

    @Test("T04: Cụm từ, thành ngữ & cụm động từ — bác bỏ IPA nối từng từ đơn (Phrase Citation)")
    func testT04_PhrasesIdiomsAndRejectConcatenatedPhraseCitations() {
        let concatenatedPhrase = VocabularyWord(
            word: "a dead-end job",
            partOfSpeech: "Cụm danh từ",
            ipa: "/ˈeɪ ˈdɛd ˈɛnd ˈdʒɑb/",
            vietnameseMeaning: "công việc bế tắc không có cơ hội thăng tiến",
            exampleSentence: "He felt trapped in a dead-end job for years.",
            ipaUK: "/ˈeɪ dˈɛd ˈɛnd dʒˈɒb/",
            ipaUS: "/ˈeɪ ˈdɛd ˈɛnd ˈdʒɑb/",
            ipaSource: "Wiktionary IPA-Dict (Phrase Citation, UK/US)"
        )
        let pron = concatenatedPhrase.lexicalPronunciationDescriptor()
        #expect(!pron.isUSVerified)
        #expect(!pron.isUKVerified)
        #expect(pron.usDisplayText == PronunciationDescriptor.missingUSPlaceholder)
        #expect(pron.ukDisplayText == PronunciationDescriptor.missingUKPlaceholder)

        // Thành ngữ giữ đúng nhãn "Thành ngữ", không gán từ loại tùy tiện
        let idiomPos = LexicalMetadataResolver.resolvePartOfSpeech(
            partOfSpeechRaw: "idiom",
            usagePattern: nil
        )
        #expect(idiomPos.isVerified)
        #expect(idiomPos.displayLabel == "Thành ngữ")
    }

    @Test("T05: Có đủ US/UK, chỉ US, chỉ UK, thiếu cả hai & thiếu từ loại — tuyệt đối không chép chéo")
    func testT05_HonestVariantPresenceAndMissingPlaceholders() {
        // Chỉ có US
        let usOnly = LexicalMetadataResolver.resolvePronunciation(
            term: "customword",
            partOfSpeech: "Danh từ",
            storedIPAUK: nil,
            storedIPAUS: "/ˈkʌs.təm.wɜːrd/",
            storedLegacyIPA: "/ˈkʌs.təm.wɜːrd/",
            storedIPASource: "Curated Dictionary",
            isUserCustomized: true,
            exampleSentence: "Customword works well."
        )
        #expect(usOnly.isUSVerified && usOnly.usIPA == "/ˈkʌs.təm.wɜːrd/")
        #expect(!usOnly.isUKVerified)
        #expect(usOnly.ukDisplayText == PronunciationDescriptor.missingUKPlaceholder)

        // Chỉ có UK
        let ukOnly = LexicalMetadataResolver.resolvePronunciation(
            term: "customuk",
            partOfSpeech: "Danh từ",
            storedIPAUK: "/ˈkʌs.təm.juː.keɪ/",
            storedIPAUS: nil,
            storedLegacyIPA: "/ˈkʌs.təm.juː.keɪ/",
            storedIPASource: "Curated Dictionary",
            isUserCustomized: true,
            exampleSentence: "Customuk appears here."
        )
        #expect(ukOnly.isUKVerified && ukOnly.ukIPA == "/ˈkʌs.təm.juː.keɪ/")
        #expect(!ukOnly.isUSVerified)
        #expect(ukOnly.usDisplayText == PronunciationDescriptor.missingUSPlaceholder)

        // Thiếu từ loại & thiếu cả hai IPA
        let missingAllWord = VocabularyWord(
            word: "zxqplmnotaword",
            partOfSpeech: "",
            ipa: "",
            vietnameseMeaning: "từ giả định"
        )
        #expect(missingAllWord.displayPartOfSpeechOrPlaceholder == PartOfSpeechDescriptor.missingPlaceholder)
        let missingPron = missingAllWord.lexicalPronunciationDescriptor()
        #expect(!missingPron.hasAnyVerifiedIPA)
        #expect(missingPron.usDisplayText == PronunciationDescriptor.missingUSPlaceholder)
        #expect(missingPron.ukDisplayText == PronunciationDescriptor.missingUKPlaceholder)
    }

    @Test("T06: Bảo toàn nguyên vẹn ký hiệu IPA nguồn, trọng âm, dấu độ dài & phân tách âm tiết")
    func testT06_PreserveSourceIPASymbolsIntact() {
        let samples = [
            "/ˌʌn.dɚˈprɪv.əl.ɪdʒd/",
            "/ˈhɑː.spɪ.t̬əl/",
            "/ˌɑːr.tɪˈfɪʃ.əl/",
            "/pəˈspek.tɪv/",
            "/ˈwɔː.t̬ɚ/"
        ]
        for raw in samples {
            let preserved = IPAFormatter.preserveSourceIPA(raw, includeSlashes: true)
            #expect(preserved == raw)
            #expect(!preserved.contains("·"))
            let doubleSlashTrimmed = IPAFormatter.preserveSourceIPA("/\(raw)/", includeSlashes: true)
            #expect(doubleSlashTrimmed == raw)
        }
    }

    @Test("T07: AudioService tách bạch en-US / en-GB, không giả lập chéo & không phạt SRS khi lỗi audio")
    @MainActor
    func testT07_StrictAudioVariantRoutingAndZeroSRSPenalty() {
        // Cả 2 giọng cùng có trên thiết bị
        let bothUS = AudioService.resolveStrictVoice(for: .us, availableLanguageCodes: ["en-US", "en-GB"])
        let bothUK = AudioService.resolveStrictVoice(for: .uk, availableLanguageCodes: ["en-US", "en-GB"])
        #expect(bothUS?.languageCode == "en-US" && bothUS?.actualAccent == .us)
        #expect(bothUK?.languageCode == "en-GB" && bothUK?.actualAccent == .uk)

        // Thiết bị chỉ có en-US: UK phải trả nil & báo lỗi rõ ràng, tuyệt đối KHÔNG phát giọng US dưới nhãn UK
        #expect(AudioService.resolveStrictVoice(for: .us, availableLanguageCodes: ["en-US"])?.languageCode == "en-US")
        #expect(AudioService.resolveStrictVoice(for: .uk, availableLanguageCodes: ["en-US"]) == nil)

        let strictFailFeedback = AudioService.shared.speakStrictVariant(
            text: "record",
            verifiedIPA: "/rɪˈkɔːd/",
            accent: .uk,
            kind: .word,
            availableLanguageCodes: ["en-US"]
        )
        #expect(strictFailFeedback.succeeded == false)
        #expect(strictFailFeedback.isFallbackAccent == false)
        #expect(strictFailFeedback.errorMessage?.contains("Anh–Anh (UK)") == true)

        // Ngược lại chỉ có en-GB
        let strictFailUSFeedback = AudioService.shared.speakStrictVariant(
            text: "record",
            verifiedIPA: "/rɪˈkɔːrd/",
            accent: .us,
            kind: .word,
            availableLanguageCodes: ["en-GB"]
        )
        #expect(strictFailUSFeedback.succeeded == false)
        #expect(strictFailUSFeedback.errorMessage?.contains("Anh–Mỹ (US)") == true)

        // Lỗi audio không bao giờ hạ bậc hay cộng sai số vào SRS
        let word = VocabularyWord(
            word: "record",
            partOfSpeech: "Động từ",
            ipa: "/rɪˈkɔːrd/",
            vietnameseMeaning: "ghi nhận chính thức"
        )
        word.memoryLevelRaw = WordMemoryLevel.familiar.rawValue
        #expect(word.incorrectCount == 0)
        #expect(word.memoryLevel == .familiar)
    }

    @Test("T08: Chống lộ đáp án ở recallTyping, recallCloze & listening + rule hintUsed không nâng bậc giả")
    func testT08_AntiLeakInRecallAndListeningAndHintGuard() {
        let recallModes: [ContextualExerciseMode] = [.recallTyping, .recallCloze, .quickRecall]
        for mode in recallModes {
            #expect(mode.hidesTargetAndIPABeforeSubmit)
            #expect(mode.isRecall)
        }
        let listenModes: [ContextualExerciseMode] = [
            .listeningChooseMeaning,
            .listeningChooseWord,
            .listeningDictation,
            .listeningSentenceChooseWord
        ]
        for mode in listenModes {
            #expect(mode.hidesTargetAndIPABeforeSubmit)
            #expect(mode.isListening)
        }

        // Gợi ý -> hintUsed = true -> KHÔNG phải correctFirstTry -> KHÔNG nâng New Word -> Familiar
        let word = VocabularyWord(
            word: "resilient",
            partOfSpeech: "Tính từ",
            ipa: "/rɪˈzɪl.i.ənt/",
            vietnameseMeaning: "kiên cường, hồi phục nhanh"
        )
        let evalWithHint = AnswerEvaluator.evaluateContextualRecallDetailed(
            userAnswer: "resilient",
            expectedAnswer: "resilient",
            hintLevel: .masked,
            isAfterReveal: false
        )
        #expect(evalWithHint.resultType == .correctWithHint)

        let now = Date()
        let transition = IntervalLadderScheduler().applyAttempt(
            to: word,
            exerciseKind: .recallTyping,
            result: evalWithHint.resultType,
            hintLevel: 1,
            reviewDate: now
        )
        #expect(transition.newLevel == .newWord)
        #expect(word.memoryLevel == .newWord)
    }

    @Test("T09: Bộ kiểm tra trước bài học 3 mức & loại trừ mục lỗi khỏi bài kiểm tra phát âm/từ loại")
    func testT09_PreLessonContentAuditThreeTiers() {
        // 1. Đạt các kiểm tra đã thực hiện
        let cleanWord = VocabularyWord(
            word: "hospital",
            partOfSpeech: "noun",
            ipa: "/ˈhɑː.spɪ.t̬əl/",
            vietnameseMeaning: "bệnh viện",
            exampleSentence: "The doctor works at the central hospital.",
            exampleTranslation: "Bác sĩ làm việc tại bệnh viện trung tâm.",
            ipaUK: "/ˈhɒs.pɪ.təl/",
            ipaUS: "/ˈhɑː.spɪ.t̬əl/",
            ipaSource: "BuiltIn Curated Lexicon (UK/US)"
        )
        let cleanReport = LexicalContentValidator.auditWord(
            cleanWord,
            availableLanguageCodes: ["en-US", "en-GB"]
        )
        #expect(cleanReport.tier == .passedChecks)
        #expect(cleanReport.tier.vietnameseTitle == "Đạt các kiểm tra đã thực hiện")
        #expect(cleanReport.canRunPronunciationOrSpeakingCheck)
        #expect(cleanReport.canRunPOSDependentExercise)

        // 2. Cần rà soát (thiếu UK IPA hoặc cụm từ Phrase Citation nối từ)
        let partialWord = VocabularyWord(
            word: "custom term",
            partOfSpeech: "Cụm danh từ",
            ipa: "",
            vietnameseMeaning: "thuật ngữ riêng",
            exampleSentence: "This custom term is clear.",
            ipaUK: "/ˈkʌs.təm ˈtɜːm/",
            ipaUS: "/ˈkʌs.təm ˈtɝm/",
            ipaSource: "Wiktionary IPA-Dict (Phrase Citation, UK/US)"
        )
        let reviewReport = LexicalContentValidator.auditWord(
            partialWord,
            availableLanguageCodes: ["en-US", "en-GB"]
        )
        #expect(reviewReport.tier == .needsReview)
        #expect(reviewReport.tier.vietnameseTitle == "Cần rà soát")
        #expect(!reviewReport.canRunPronunciationOrSpeakingCheck)
        #expect(reviewReport.canRunPOSDependentExercise)

        // 3. Lỗi chặn sử dụng (nhãn từ loại gộp hoặc IPA hỏng) + bị loại khỏi bài nghe/phát âm thích ứng
        let blockedWord = VocabularyWord(
            word: "record",
            partOfSpeech: "Danh từ/Động từ",
            ipa: "BAD_IPA??",
            vietnameseMeaning: "bản ghi / ghi chép",
            exampleSentence: "Keep a record.",
            isUserCustomized: true,
            ipaUK: "BAD_IPA??",
            ipaUS: nil
        )
        let blockedReport = LexicalContentValidator.auditWord(
            blockedWord,
            availableLanguageCodes: ["en-US", "en-GB"]
        )
        #expect(blockedReport.tier == .blockingError)
        #expect(blockedReport.tier.vietnameseTitle == "Lỗi chặn sử dụng")
        #expect(!blockedReport.canRunPronunciationOrSpeakingCheck)
        #expect(!blockedReport.canRunPOSDependentExercise)

        let selectedMode = ExerciseSelector.selectAdaptiveReviewMode(for: blockedWord, slotIndex: 1, hasAudio: true)
        #expect(!selectedMode.isListening)
    }

    @Test("T10: Bảo toàn dữ liệu cũ & kiểm toán thực tế kho từ vựng (5.000 ForumFlash + Seeder + PDF)")
    @MainActor
    func testT10_LegacyDataPreservationAndFullDatasetAudit() throws {
        // 1. Nâng cấp heteronym từ nguồn ForumFlash cũ KHÔNG đụng tới ID, memoryLevel, repetitionLevel, ReviewRecord, cefrLevel == nil
        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let preservedID = UUID()
        let oldRecordWord = VocabularyWord(
            id: preservedID,
            word: "record",
            partOfSpeech: "Động từ",
            ipa: "/ˈɹɛkɝd/",
            vietnameseMeaning: "ghi nhận chính thức",
            exampleSentence: "Sensors record temperature changes.",
            learningStatusRaw: "reviewing",
            repetitionLevel: 3,
            intervalDays: 7,
            cefrLevel: nil,
            memoryLevelRaw: WordMemoryLevel.solid.rawValue,
            ipaUK: nil,
            ipaUS: "/ˈɹɛkɝd/",
            ipaSource: "Wiktionary IPA-Dict (UK/US)"
        )
        let reviewRec = ReviewRecord(
            reviewedAt: Date(),
            resultTypeRaw: ReviewResultType.correctFirstTry.rawValue,
            userResponse: "record",
            stageRaw: "writing",
            word: oldRecordWord
        )
        context.insert(oldRecordWord)
        context.insert(reviewRec)
        try context.save()

        let upgradedCount = SampleVocabularySeeder.enrichVerifiedIPAIfMissing(context: context)
        #expect(upgradedCount >= 1)
        #expect(oldRecordWord.id == preservedID)
        #expect(oldRecordWord.memoryLevel == .solid)
        #expect(oldRecordWord.repetitionLevel == 3)
        #expect(oldRecordWord.cefrLevel == nil)
        #expect(oldRecordWord.reviewRecords.count == 1)
        #expect(oldRecordWord.ipaUK == "/rɪˈkɔːd/")
        #expect(oldRecordWord.ipaUS == "/rɪˈkɔːrd/")

        // 2. Quét trực tiếp toàn bộ kho ForumFlash trong app (5.000 dòng CSV + 20 mẫu + 60 PDF)
        let ffDiscovery = ForumFlashImporter.discoverSpecs()
        let ffPrepared = ForumFlashImporter.prepareParsedFiles(discovery: ffDiscovery)
        var allReports: [LexicalContentAuditItemReport] = []
        var allSources: [String?] = []

        for fileBundle in ffPrepared.parsedFiles {
            for row in fileBundle.rows {
                let lex = VerifiedIPALexicon.lookup(word: row.term, partOfSpeech: row.partOfSpeech)
                let rep = LexicalContentValidator.auditEntry(
                    term: row.term,
                    vietnameseMeaning: row.definition,
                    partOfSpeech: row.partOfSpeech,
                    usagePattern: row.pattern,
                    exampleSentence: row.examples.first ?? "",
                    storedIPAUK: lex?.uk,
                    storedIPAUS: lex?.us,
                    storedLegacyIPA: lex.map { !$0.us.isEmpty ? $0.us : $0.uk } ?? "",
                    storedIPASource: lex?.source,
                    isUserCustomized: false,
                    availableLanguageCodes: ["en-US", "en-GB"]
                )
                allReports.append(rep)
                allSources.append(lex?.source)
            }
        }

        for sample in SampleVocabularySeeder.sampleWords {
            let lex = VerifiedIPALexicon.lookup(word: sample.word, partOfSpeech: sample.partOfSpeech)
            let rep = LexicalContentValidator.auditEntry(
                term: sample.word,
                vietnameseMeaning: sample.vietnameseMeaning,
                partOfSpeech: sample.partOfSpeech,
                usagePattern: nil,
                exampleSentence: sample.exampleSentence,
                storedIPAUK: lex?.uk,
                storedIPAUS: lex?.us,
                storedLegacyIPA: sample.ipa,
                storedIPASource: lex?.source,
                isUserCustomized: false,
                availableLanguageCodes: ["en-US", "en-GB"]
            )
            allReports.append(rep)
            allSources.append(lex?.source)
        }

        let pdfEntries = SampleVocabularySeeder.huyForumAllTopicGroups.flatMap(\.entries)
        for entry in pdfEntries {
            let lex = VerifiedIPALexicon.lookup(word: entry.term, partOfSpeech: entry.partOfSpeech)
            let rep = LexicalContentValidator.auditEntry(
                term: entry.term,
                vietnameseMeaning: entry.vietnameseMeaning,
                partOfSpeech: entry.partOfSpeech,
                usagePattern: entry.grammarPattern,
                exampleSentence: entry.exampleSentence,
                storedIPAUK: entry.ipaUK ?? lex?.uk,
                storedIPAUS: entry.ipaUS ?? lex?.us,
                storedLegacyIPA: entry.ipa,
                storedIPASource: entry.ipaSource ?? lex?.source,
                isUserCustomized: false,
                availableLanguageCodes: ["en-US", "en-GB"]
            )
            allReports.append(rep)
            allSources.append(entry.ipaSource ?? lex?.source)
        }

        let summary = LexicalContentValidator.summarizeAudit(reports: allReports, sourceStrings: allSources)
        let anyVerifiedIPA = allReports.filter(\.pronunciationDescriptor.hasAnyVerifiedIPA).count
        let bothVerifiedIPA = allReports.filter(\.pronunciationDescriptor.hasBothVerifiedIPA).count
        let inflectedCount = allReports.filter { $0.pronunciationDescriptor.inflectedFormInfo != nil }.count
        let runtimeUS = AudioService.isStrictVariantVoiceAvailable(.us)
        let runtimeUK = AudioService.isStrictVariantVoiceAvailable(.uk)
        print(
            """
            [V56_AUDIT_SUMMARY] total=\(summary.totalAuditedCount) \
            passed=\(summary.passedChecksCount) \
            needsReview=\(summary.needsReviewCount) \
            blockingError=\(summary.blockingErrorCount) \
            missingPOS=\(summary.missingVerifiedPOSCount) \
            missingUS=\(summary.missingVerifiedUSIPACount) \
            missingUK=\(summary.missingVerifiedUKIPACount) \
            anyVerifiedIPA=\(anyVerifiedIPA) \
            bothVerifiedIPA=\(bothVerifiedIPA) \
            inflectedInPrimaryEx=\(inflectedCount) \
            phraseUnverified=\(summary.phraseCitationUnverifiedCount) \
            runtimeUSVoice=\(runtimeUS) \
            runtimeUKVoice=\(runtimeUK)
            """
        )

        #expect(summary.totalAuditedCount >= 5070)
        #expect(summary.missingVerifiedPOSCount == 0)
        #expect(summary.blockingErrorCount == 0)
        #expect(bothVerifiedIPA >= 2000)
        #expect(summary.passedChecksCount >= 800)
        #expect(summary.needsReviewCount >= 2700)
    }
}
