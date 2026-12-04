import SwiftUI
import SwiftData

/// Màn hình Thêm từ hàng loạt (tối đa 5 từ một lần) với tự động đề xuất & tạo Topic trực tiếp (V17.0 §5 & §6)
public struct AddWordSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \VocabularyTopic.name) private var allCollections: [VocabularyTopic]

    private let initialCollection: VocabularyTopic?

    @State private var bulkRawInput: String = ""
    @State private var overflowWarningCount: Int = 0
    @State private var duplicateTermsWarning: [String] = []

    @State private var suggestions: [SampleVocabularySeeder.BulkWordSuggestionItem] = []
    @State private var expandedItemIDs: Set<UUID> = []
    @State private var editingSuggestionID: UUID? = nil

    @State private var selectedCollectionIDs: Set<UUID> = []
    @State private var selectedTopicTags: Set<String> = []
    @State private var existingTopicTags: [String] = []
    @State private var customTopicsPool: [String] = [
        "Nội thất", "Sức khỏe", "Cơ thể", "Công việc", "Thiết kế", "Lập trình iOS", "Phỏng vấn"
    ]
    @State private var newTopicInput: String = ""

    private let partsOfSpeech = ["noun", "verb", "adjective", "adverb", "interjection", "phrase", "idiom"]
    private let cefrOptions = ["", "A1", "A2", "B1", "B2", "C1", "C2"]

    public init(initialTopic: VocabularyTopic? = nil) {
        self.initialCollection = initialTopic
        if let initialTopic {
            _selectedCollectionIDs = State(initialValue: [initialTopic.id])
        }
    }

    private var validSuggestionsToSave: [SampleVocabularySeeder.BulkWordSuggestionItem] {
        suggestions.filter {
            $0.isIncludedForSave &&
            !$0.term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !$0.activeSense.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var availableTopicTags: [String] {
        var set = customTopicsPool
        for tag in existingTopicTags where !set.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            set.append(tag)
        }
        return set
    }

    public var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: Theme.Spacing.large) {
                    // 1. Ô nhập tối đa 5 từ (mỗi từ 1 dòng) + nút "Tra cứu" (§5.1 & §5.2)
                    bulkInputSection

                    // 2. Kết quả tra cứu & chỉnh sửa từng từ (§5.3)
                    if !suggestions.isEmpty {
                        lookupResultsSection
                    }

                    // 3. Chọn Topic phân loại & tạo Topic mới ngay trong sheet (§6)
                    topicManagementSection

                    // 4. Chọn Collection đích
                    collectionSelectionSection

                    // 5. Nút Lưu hàng loạt ("Lưu X từ" — §5.4)
                    if !validSuggestionsToSave.isEmpty {
                        PrimaryButton(
                            title: "Lưu \(validSuggestionsToSave.count) từ",
                            icon: "checkmark.circle.fill"
                        ) {
                            saveValidWords()
                        }
                        .accessibilityIdentifier("bulk_save_words_button")
                    }

                    Spacer(minLength: 40)
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.top, Theme.Spacing.regular)
            }
            .background(Theme.Colors.background.ignoresSafeArea())
            .navigationTitle("Thêm từ mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                if existingTopicTags.isEmpty {
                    let descriptor = FetchDescriptor<VocabularyWord>(predicate: #Predicate { $0.topicTagsRaw != nil })
                    let tagged = (try? modelContext.fetch(descriptor)) ?? []
                    existingTopicTags = tagged.flatMap(\.topicTags)
                }
            }
        }
    }

    // MARK: - 1. Bulk Input Section (§5.1)
    private var bulkInputSection: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Nhập từ tiếng Anh (mỗi dòng 1 từ, tối đa 5 từ)")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Spacer()
                    let lineCount = SampleVocabularySeeder.parseBulkInputLines(bulkRawInput, maxCount: 5).validTerms.count
                    Text("\(lineCount)/5")
                        .font(AppTypography.metadataLabel.monospacedDigit())
                        .foregroundStyle(lineCount == 5 ? Theme.Colors.champagneGold : Theme.Colors.adaptiveSecondaryText)
                }

                ZStack(alignment: .topLeading) {
                    if bulkRawInput.isEmpty {
                        Text("hello\nfurniture\nbalcony\ndisease\nappointment")
                            .font(AppTypography.textInputAndSearch)
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText.opacity(0.65))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $bulkRawInput)
                        .font(AppTypography.textInputAndSearch)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .scrollContentBackground(.hidden)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .frame(minHeight: 112, maxHeight: 140)
                        .padding(6)
                }
                .background(Theme.Colors.background)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                )

                if overflowWarningCount > 0 {
                    Text("Chỉ lấy 5 từ đầu tiên (đã bỏ qua \(overflowWarningCount) dòng vượt giới hạn 5 từ/lần).")
                        .font(Theme.Typography.tiny)
                        .foregroundStyle(Theme.Colors.amberWarning)
                }

                if !duplicateTermsWarning.isEmpty {
                    Text("Đã tự động loại bỏ từ trùng: \(duplicateTermsWarning.joined(separator: ", ")).")
                        .font(Theme.Typography.tiny)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                }

                let isLookupDisabled = bulkRawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button {
                    performBulkLookup()
                } label: {
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon(
                            "sparkle.magnifyingglass",
                            size: 16,
                            color: isLookupDisabled ? Theme.Colors.adaptiveSecondaryText : .white,
                            accentColor: Color(hex: 0xFFC800)
                        )
                        Text("Tra cứu")
                    }
                    .font(AppTypography.primaryButton)
                    .foregroundStyle(isLookupDisabled ? Theme.Colors.adaptiveSecondaryText : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(isLookupDisabled ? Theme.Colors.adaptiveTrack : Theme.Colors.prepBlue)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(isLookupDisabled)
                .accessibilityIdentifier("bulk_lookup_button")
            }
        }
    }

    private var lookupResultsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Đề xuất (\(suggestions.count) từ)")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)

            ForEach($suggestions) { $item in
                suggestionCard(for: $item)
            }
        }
    }

    private func suggestionCard(for item: Binding<SampleVocabularySeeder.BulkWordSuggestionItem>) -> some View {
        let val = item.wrappedValue
        let sense = val.activeSense
        let isExpanded = expandedItemIDs.contains(val.id)
        let isEditing = (editingSuggestionID == val.id)

        return AppCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    Button {
                        item.wrappedValue.isIncludedForSave.toggle()
                    } label: {
                        ScrollingoInlineIcon(
                            val.isIncludedForSave ? "checkmark.circle.fill" : "circle",
                            size: 20,
                            color: val.isIncludedForSave ? Theme.Colors.emeraldSuccess : Theme.Colors.adaptiveSecondaryText
                        )
                        .frame(minWidth: 32, minHeight: 32)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(val.isIncludedForSave ? "Bỏ chọn lưu từ \(val.term)" : "Chọn lưu từ \(val.term)")

                    #if canImport(UIKit)
                    if let thumb = VocabularyIllustrationService.shared.illustrationImage(forSense: sense, term: val.term) {
                        Image(uiImage: thumb)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 48, height: 38)
                            .background(Theme.Colors.adaptiveTrack)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    #endif

                    VStack(alignment: .leading, spacing: 3) {
                        // Dòng định dạng chuẩn §4.2 & §5.3: word — pos — CEFR — nghĩa
                        HStack(spacing: 6) {
                            Text(val.term)
                                .font(Theme.Typography.headline)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                            Text("·")
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                            Text(sense.partOfSpeech)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.adaptiveGoldText)

                            if let cefr = sense.cefrLevel, !cefr.isEmpty {
                                Text(cefr)
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 10.5, relativeTo: .caption2))
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Theme.Colors.champagneGold.opacity(0.28))
                                    .clipShape(Capsule())
                            }

                            Text("·")
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)

                            Text(sense.vietnameseMeaning)
                                .font(Theme.Typography.bodyBold)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    Button {
                        if expandedItemIDs.contains(val.id) {
                            expandedItemIDs.remove(val.id)
                        } else {
                            expandedItemIDs.insert(val.id)
                        }
                    } label: {
                        ScrollingoInlineIcon(
                            isExpanded ? "chevron.up" : "chevron.down",
                            size: 13,
                            color: Theme.Colors.adaptiveSecondaryText
                        )
                        .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(isExpanded ? "Thu gọn chi tiết \(val.term)" : "Mở rộng chi tiết \(val.term)")

                    Button {
                        if isEditing {
                            editingSuggestionID = nil
                        } else {
                            expandedItemIDs.insert(val.id)
                            editingSuggestionID = val.id
                        }
                    } label: {
                        ScrollingoInlineIcon(
                            "pencil",
                            size: 13,
                            color: Theme.Colors.champagneGold
                        )
                        .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(isEditing ? "Xong sửa \(val.term)" : "Chỉnh sửa \(val.term)")
                }

                // Nếu từ có nhiều nghĩa (Other senses — §5.3), cho phép người dùng chọn nghĩa phù hợp
                if val.senses.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(val.senses.enumerated()), id: \.offset) { idx, senseOption in
                                let selected = (val.selectedSenseIndex == idx)
                                Button {
                                    item.wrappedValue.selectedSenseIndex = idx
                                } label: {
                                    Text("Nghĩa \(idx + 1): \(senseOption.vietnameseMeaning) (\(senseOption.partOfSpeech))")
                                        .font(selected ? AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2) : AppTypography.custom(.notoSansMedium, size: 11.5, relativeTo: .caption2))
                                        .foregroundStyle(selected ? .white : Theme.Colors.adaptivePrimaryText)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(selected ? Theme.Colors.prepBlue : Theme.Colors.adaptiveTrack)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                if isExpanded {
                    Divider()

                    if isEditing {
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("Từ tiếng Anh", text: item.term)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)

                            HStack(spacing: 8) {
                                Picker("Từ loại", selection: Binding(
                                    get: { item.wrappedValue.activeSense.partOfSpeech },
                                    set: { item.wrappedValue.activeSense.partOfSpeech = $0 }
                                )) {
                                    ForEach(partsOfSpeech, id: \.self) { pos in
                                        Text(pos).tag(pos)
                                    }
                                }
                                .pickerStyle(.menu)

                                Picker("CEFR", selection: Binding(
                                    get: { item.wrappedValue.activeSense.cefrLevel ?? "" },
                                    set: { item.wrappedValue.activeSense.cefrLevel = $0.isEmpty ? nil : $0 }
                                )) {
                                    ForEach(cefrOptions, id: \.self) { lvl in
                                        Text(lvl.isEmpty ? "Không gắn CEFR" : lvl).tag(lvl)
                                    }
                                }
                                .pickerStyle(.menu)
                            }

                            TextField("IPA (VD: /ˈfɜː.nɪ.tʃər/)", text: Binding(
                                get: { item.wrappedValue.activeSense.ipa },
                                set: { item.wrappedValue.activeSense.ipa = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)

                            TextField("Nghĩa tiếng Việt", text: Binding(
                                get: { item.wrappedValue.activeSense.vietnameseMeaning },
                                set: { item.wrappedValue.activeSense.vietnameseMeaning = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)

                            TextField("Giải thích ngắn", text: Binding(
                                get: { item.wrappedValue.activeSense.explanation },
                                set: { item.wrappedValue.activeSense.explanation = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)

                            TextField("Ví dụ tiếng Anh", text: Binding(
                                get: { item.wrappedValue.activeSense.exampleSentence },
                                set: { item.wrappedValue.activeSense.exampleSentence = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)

                            TextField("Dịch câu ví dụ", text: Binding(
                                get: { item.wrappedValue.activeSense.exampleTranslation },
                                set: { item.wrappedValue.activeSense.exampleTranslation = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            if !sense.ipa.isEmpty {
                                Text("IPA: \(sense.ipa)")
                                    .font(Theme.Typography.ipa)
                                    .foregroundStyle(Theme.Colors.champagneGold)
                            }
                            if !sense.exampleSentence.isEmpty {
                                Text("Ví dụ: \"\(sense.exampleSentence)\"")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            }
                            if !sense.exampleTranslation.isEmpty {
                                Text("Dịch: \(sense.exampleTranslation)")
                                    .font(Theme.Typography.tiny)
                                    .foregroundStyle(Theme.Colors.adaptiveGoldText)
                            }
                        }
                    }
                }
            }
        }
    }

    private var topicManagementSection: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Chủ đề")
                    .font(Theme.Typography.bodyBold)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(availableTopicTags, id: \.self) { tag in
                            let isSelected = selectedTopicTags.contains(tag)
                            Button {
                                if isSelected {
                                    selectedTopicTags.remove(tag)
                                } else {
                                    selectedTopicTags.insert(tag)
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(tag)
                                    if isSelected {
                                        ScrollingoInlineIcon("checkmark", size: 11, color: .white)
                                    }
                                }
                                .font(isSelected ? AppTypography.metadataLabel : AppTypography.settingsDescription)
                                .foregroundStyle(isSelected ? .white : Theme.Colors.adaptivePrimaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(isSelected ? Theme.Colors.prepBlue : Theme.Colors.adaptiveTrack)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("Tạo chủ đề mới (VD: Lập trình iOS)...", text: $newTopicInput)
                        .font(AppTypography.textInputAndSearch)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Theme.Colors.background)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                        )

                    Button {
                        createInlineTopicTag()
                    } label: {
                        Text("+ Tạo chủ đề")
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Theme.Colors.champagneGold.opacity(0.3))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.borderless)
                    .disabled(newTopicInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var collectionSelectionSection: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Bộ từ")
                    .font(Theme.Typography.bodyBold)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(allCollections.filter { $0.isAddedToLibrary }) { col in
                            let isSelected = selectedCollectionIDs.contains(col.id)
                            Button {
                                if isSelected {
                                    selectedCollectionIDs.remove(col.id)
                                } else {
                                    selectedCollectionIDs.insert(col.id)
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    ScrollingoInlineIcon(
                                        col.iconName,
                                        size: 13,
                                        color: isSelected ? .white : Theme.Colors.adaptiveAccent(fromHex: col.colorHex),
                                        accentColor: Color(hex: 0xFFC800)
                                    )
                                    Text(col.displayTitle)
                                    if isSelected {
                                        ScrollingoInlineIcon("checkmark", size: 11, color: .white)
                                    }
                                }
                                .font(isSelected ? AppTypography.metadataLabel : AppTypography.settingsDescription)
                                .foregroundStyle(isSelected ? .white : Theme.Colors.adaptivePrimaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(isSelected ? Theme.Colors.prepBlue : Theme.Colors.adaptiveTrack)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Actions
    private func performBulkLookup() {
        let result = SampleVocabularySeeder.lookupSuggestions(for: bulkRawInput)
        suggestions = result.items
        overflowWarningCount = result.overflowCount
        duplicateTermsWarning = result.duplicates
    }

    private func createInlineTopicTag() {
        let trimmed = newTopicInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !customTopicsPool.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            customTopicsPool.append(trimmed)
        }
        selectedTopicTags.insert(trimmed)
        newTopicInput = ""
    }

    private func saveValidWords() {
        let targetCollections = allCollections.filter { selectedCollectionIDs.contains($0.id) }
        let primaryCol = targetCollections.first ?? initialCollection
        let saved = SampleVocabularySeeder.saveBulkSuggestions(
            validSuggestionsToSave,
            to: primaryCol,
            topicTags: Array(selectedTopicTags),
            context: modelContext
        )

        var touchedTopicsByID: [UUID: VocabularyTopic] = [:]
        if let primaryCol {
            touchedTopicsByID[primaryCol.id] = primaryCol
        }
        for col in targetCollections {
            touchedTopicsByID[col.id] = col
        }

        // Nếu người dùng chọn nhiều Collection cho lần thêm này, liên kết đủ mà không nhân bản từ
        if targetCollections.count > 1 {
            for word in saved {
                for col in targetCollections where !word.topics.contains(where: { $0.id == col.id }) {
                    word.topics.append(col)
                }
            }
        }

        for topic in touchedTopicsByID.values {
            topic.recalculateCachedSummary()
        }
        try? modelContext.save()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
        dismiss()
    }
}
