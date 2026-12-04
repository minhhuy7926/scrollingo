import SwiftUI
import SwiftData
import PhotosUI

/// Màn hình Chỉnh sửa toàn diện nội dung từ vựng (V17.0 §7 + V21.0 Visual Memory)
public struct EditWordSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \VocabularyTopic.name) private var allCollections: [VocabularyTopic]

    @Bindable var word: VocabularyWord

    @State private var wordText: String
    @State private var partOfSpeech: String
    @State private var cefrLevel: String
    @State private var ipa: String
    @State private var vietnameseMeaning: String
    @State private var explanation: String
    @State private var usagePattern: String
    @State private var exampleSentence: String
    @State private var exampleTranslation: String
    @State private var selectedCollectionIDs: Set<UUID>
    @State private var topicTags: [String]
    @State private var newTopicInput: String = ""
    @State private var errorMessage: String?
    private enum StagedIllustrationChange {
        case customData(Data)
        case resetToDefault
        case disable
    }

    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var illustrationStatusMessage: String? = nil
    @State private var stagedIllustrationChange: StagedIllustrationChange? = nil

    private let basePartsOfSpeech = [
        "Danh từ", "Cụm danh từ", "Động từ", "Cụm động từ",
        "Tính từ", "Cụm tính từ", "Thành ngữ", "Cụm giới từ",
        "noun", "verb", "adjective", "adverb", "interjection", "idiom", "phrase"
    ]
    private var partsOfSpeech: [String] {
        if basePartsOfSpeech.contains(partOfSpeech) {
            return basePartsOfSpeech
        }
        return [partOfSpeech] + basePartsOfSpeech
    }
    private let cefrOptions = ["", "A1", "A2", "B1", "B2", "C1", "C2"]

    public init(word: VocabularyWord) {
        self.word = word
        _wordText = State(initialValue: word.word)
        _partOfSpeech = State(initialValue: word.partOfSpeech)
        _cefrLevel = State(initialValue: word.cefrLevel ?? "")
        _ipa = State(initialValue: word.ipa)
        _vietnameseMeaning = State(initialValue: word.vietnameseMeaning)
        _explanation = State(initialValue: word.englishDefinition ?? "")
        _usagePattern = State(initialValue: word.effectiveUsagePattern ?? "")
        _exampleSentence = State(initialValue: word.exampleSentence)
        _exampleTranslation = State(initialValue: word.exampleTranslation)
        _selectedCollectionIDs = State(initialValue: Set(word.topics.map { $0.id }))
        _topicTags = State(initialValue: word.topicTags)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin cốt lõi") {
                    TextField("Từ tiếng Anh", text: $wordText)
                        .font(AppTypography.textInputAndSearch)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    Picker("Từ loại", selection: $partOfSpeech) {
                        ForEach(partsOfSpeech, id: \.self) { pos in
                            Text(pos).tag(pos)
                        }
                    }

                    Picker("Cấp độ CEFR", selection: $cefrLevel) {
                        ForEach(cefrOptions, id: \.self) { lvl in
                            Text(lvl.isEmpty ? "Không gắn CEFR" : lvl).tag(lvl)
                        }
                    }

                    TextField("Phiên âm IPA", text: $ipa)
                        .font(AppTypography.textInputAndSearch)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    TextField("Nghĩa tiếng Việt", text: $vietnameseMeaning)
                        .font(AppTypography.textInputAndSearch)

                    TextField("Cấu trúc câu", text: $usagePattern, axis: .vertical)
                        .font(AppTypography.textInputAndSearch)
                        .lineLimit(1...3)

                    TextField("Giải thích ngắn", text: $explanation, axis: .vertical)
                        .font(AppTypography.textInputAndSearch)
                        .lineLimit(2...4)
                }

                Section("Câu ví dụ") {
                    TextField("Ví dụ tiếng Anh", text: $exampleSentence, axis: .vertical)
                        .font(AppTypography.textInputAndSearch)
                        .lineLimit(2...3)
                    TextField("Dịch tiếng Việt", text: $exampleTranslation, axis: .vertical)
                        .font(AppTypography.textInputAndSearch)
                        .lineLimit(2...3)
                }

                Section("Hình minh họa") {
                    VocabularyIllustrationCardView(word: word, height: 120, showFallbackBadge: true)
                        .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack(spacing: 8) {
                            ScrollingoInlineIcon("photo.on.rectangle.angled", size: 16, color: Theme.Colors.champagneGold)
                            Text("Chọn ảnh từ Thư viện Photos")
                                .font(AppTypography.settingsLabel)
                                .foregroundStyle(Theme.Colors.champagneGold)
                        }
                    }

                    Button {
                        stagedIllustrationChange = .resetToDefault
                        illustrationStatusMessage = "Sẽ khôi phục hình minh họa mặc định khi bạn bấm Lưu."
                    } label: {
                        HStack(spacing: 8) {
                            ScrollingoInlineIcon("sparkles", size: 16, color: Theme.Colors.prepBlue)
                            Text("Dùng minh họa mặc định theo nghĩa")
                                .font(AppTypography.settingsLabel)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        }
                    }

                    if word.isIllustrationDisabled != true {
                        Button(role: .destructive) {
                            stagedIllustrationChange = .disable
                            illustrationStatusMessage = "Sẽ ẩn hình minh họa khi bạn bấm Lưu."
                        } label: {
                            HStack(spacing: 8) {
                                ScrollingoInlineIcon("eye.slash", size: 16, color: Theme.Colors.softRedError)
                                Text("Ẩn hình minh họa")
                                    .font(AppTypography.settingsLabel)
                                    .foregroundStyle(Theme.Colors.softRedError)
                            }
                        }
                    }

                    if let statusMsg = illustrationStatusMessage {
                        Text(statusMsg)
                            .font(Theme.Typography.tiny)
                            .foregroundStyle(Theme.Colors.emeraldSuccess)
                    }
                }
                .onChange(of: selectedPhotoItem) { _, newItem in
                    guard let newItem else { return }
                    Task { @MainActor in
                        defer { selectedPhotoItem = nil }
                        if let data = try? await newItem.loadTransferable(type: Data.self), !data.isEmpty {
                            stagedIllustrationChange = .customData(data)
                            illustrationStatusMessage = "Đã chọn ảnh mới. Bấm \"Lưu\" để áp dụng cho từ này."
                        } else {
                            illustrationStatusMessage = "Không thể đọc tệp ảnh vừa chọn."
                        }
                    }
                }

                Section("Chủ đề") {
                    if !topicTags.isEmpty {
                        ForEach(topicTags, id: \.self) { tag in
                            HStack {
                                Text(tag)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Spacer()
                                Button(role: .destructive) {
                                    topicTags.removeAll(where: { $0 == tag })
                                } label: {
                                    ScrollingoInlineIcon("minus.circle.fill", size: 17, color: Theme.Colors.softRedError)
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Xóa chủ đề \(tag)")
                            }
                        }
                    }

                    HStack {
                        TextField("Thêm Topic mới...", text: $newTopicInput)
                        Button("Thêm") {
                            let t = newTopicInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !t.isEmpty && !topicTags.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
                                topicTags.append(t)
                            }
                            newTopicInput = ""
                        }
                        .disabled(newTopicInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("Bộ từ") {
                    ForEach(allCollections, id: \.id) { col in
                        let isSelected = selectedCollectionIDs.contains(col.id)
                        Button {
                            toggleCollection(col.id)
                        } label: {
                            HStack {
                                ScrollingoInlineIcon(
                                    col.iconName,
                                    size: 16,
                                    color: Theme.Colors.adaptiveAccent(fromHex: col.colorHex),
                                    accentColor: Color(hex: 0xFFC800)
                                )
                                Text(col.displayTitle)
                                    .font(AppTypography.settingsLabel)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Spacer()
                                if isSelected {
                                    ScrollingoInlineIcon("checkmark", size: 14, color: Theme.Colors.emeraldSuccess)
                                }
                            }
                        }
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(Theme.Colors.softRedError)
                            .font(Theme.Typography.caption)
                    }
                }
            }
            .navigationTitle("Chỉnh sửa từ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        updateWord()
                    }
                    .bold()
                    .disabled(wordText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func toggleCollection(_ id: UUID) {
        if selectedCollectionIDs.contains(id) {
            selectedCollectionIDs.remove(id)
        } else {
            selectedCollectionIDs.insert(id)
        }
    }

    private func updateWord() {
        let trimmedWord = wordText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMeaning = vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedWord.isEmpty, !trimmedMeaning.isEmpty else {
            errorMessage = "Từ tiếng Anh và Nghĩa tiếng Việt không được để trống."
            return
        }

        let oldWord = word.word
        let oldMeaning = word.vietnameseMeaning
        let previousTopics = word.topics
        let newTopics = allCollections.filter { selectedCollectionIDs.contains($0.id) }

        let trimmedPattern = usagePattern.trimmingCharacters(in: .whitespacesAndNewlines)
        word.word = trimmedWord
        word.partOfSpeech = partOfSpeech
        word.cefrLevel = cefrLevel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : cefrLevel
        word.ipa = ipa.trimmingCharacters(in: .whitespacesAndNewlines)
        word.vietnameseMeaning = trimmedMeaning
        word.usagePattern = trimmedPattern.isEmpty ? nil : trimmedPattern
        word.grammarPattern = trimmedPattern.isEmpty ? nil : trimmedPattern
        word.englishDefinition = explanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : explanation.trimmingCharacters(in: .whitespacesAndNewlines)
        word.exampleSentence = exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines)
        word.exampleTranslation = exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        word.topicTags = topicTags
        word.topics = newTopics
        word.isUserCustomized = true

        switch stagedIllustrationChange {
        case .customData(let data):
            _ = VocabularyIllustrationService.shared.saveCustomIllustrationData(data, for: word)
        case .resetToDefault:
            VocabularyIllustrationService.shared.resetToDefaultIllustration(for: word)
        case .disable:
            VocabularyIllustrationService.shared.disableIllustration(for: word)
        case .none:
            break
        }

        // §7 V17.0: Nếu đổi spelling hoặc nghĩa cốt lõi khiến câu trả lời cũ không còn hợp lệ,
        // đánh giá lại tiến độ các stage liên quan (không xóa Review History)
        word.invalidateStagesForCoreContentEdit(oldWord: oldWord, oldMeaning: oldMeaning)

        var affectedByID: [UUID: VocabularyTopic] = [:]
        for topic in previousTopics + newTopics {
            affectedByID[topic.id] = topic
        }
        for topic in affectedByID.values {
            topic.recalculateCachedSummary()
        }

        do {
            try modelContext.save()
            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            dismiss()
        } catch {
            errorMessage = "Không thể lưu thay đổi: \(error.localizedDescription)"
        }
    }
}
