import SwiftUI
import SwiftData

// MARK: - §1.3 Sheet Bộ từ có sẵn (25 bộ ForumFlash + bộ mặc định có dữ liệu thật)
public enum CatalogCategoryFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "Tất cả"
    case dailySociety = "Đời sống & Xã hội"
    case workBusiness = "Công việc & Kinh tế"
    case academicExam = "Học thuật & Thi cử"
    case scienceTech = "Khoa học & Công nghệ"
    case environmentTravel = "Môi trường & Du lịch"

    public var id: String { rawValue }

    public func matches(_ collection: VocabularyTopic) -> Bool {
        guard self != .all else { return true }
        let combined = "\(collection.name) \(collection.effectiveOriginalTopicName) \(collection.displayTitle)".lowercased()
        switch self {
        case .all:
            return true
        case .dailySociety:
            return ["daily life", "family", "housing", "health", "food", "sport", "equality", "population", "culture", "crime", "đời sống", "gia đình", "sức khỏe", "ẩm thực"].contains { combined.contains($0) }
        case .workBusiness:
            return ["work", "business", "economy", "finance", "globalisation", "trade", "media", "công việc", "kinh tế", "tài chính", "thương mại"].contains { combined.contains($0) }
        case .academicExam:
            return ["ielts", "toeic", "education", "communication", "language", "government", "policy", "giáo dục", "giao tiếp", "ngôn ngữ", "chính sách"].contains { combined.contains($0) }
        case .scienceTech:
            return ["technology", "science", "energy", "architecture", "công nghệ", "khoa học", "năng lượng", "kiến trúc"].contains { combined.contains($0) }
        case .environmentTravel:
            return ["environment", "climate", "oceans", "water", "travel", "tourism", "transport", "mobility", "cities", "urban", "môi trường", "du lịch", "giao thông", "đô thị"].contains { combined.contains($0) }
        }
    }
}

public struct BuiltInCatalogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var searchText: String = ""
    @State private var selectedCategory: CatalogCategoryFilter = .all
    @State private var fetchedCollections: [VocabularyTopic] = []
    @State private var isLoadingCatalog: Bool = false

    public init() {}

    private var catalogCollections: [VocabularyTopic] {
        let withWords = fetchedCollections.filter {
            ($0.isBuiltIn || $0.isForumFlashCollection || $0.name == "IELTS" || $0.name == "TOEIC")
            && $0.fastTotalWordsCount > 0
        }

        let sorted = withWords.sorted { lhs, rhs in
            if lhs.isForumFlashCollection != rhs.isForumFlashCollection {
                return lhs.isForumFlashCollection && !rhs.isForumFlashCollection
            }
            return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
        }

        let byCategory = sorted.filter { selectedCategory.matches($0) }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return byCategory }
        return byCategory.filter {
            $0.displayTitle.lowercased().contains(q) ||
            $0.effectiveOriginalTopicName.lowercased().contains(q) ||
            $0.name.lowercased().contains(q) ||
            $0.collectionSubtitle.lowercased().contains(q)
        }
    }

    public var body: some View {
        let items = catalogCollections
        let unaddedItems = items.filter { !$0.isAddedToLibrary }

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    SearchField(text: $searchText, placeholder: "Tìm bộ từ tiếng Việt hoặc tiếng Anh...")

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(CatalogCategoryFilter.allCases) { category in
                                let selected = (selectedCategory == category)
                                Button {
                                    AudioService.shared.playUISound(.uiSelect)
                                    selectedCategory = category
                                } label: {
                                    Text(category.rawValue)
                                        .font(AppTypography.metadataLabel)
                                        .foregroundStyle(selected ? .white : Theme.Colors.adaptiveSecondaryText)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(selected ? Theme.Colors.prepBlue : Theme.Colors.surface)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule()
                                                .stroke(selected ? Color.clear : Theme.Colors.cardBorder, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.borderless)
                                .accessibilityAddTraits(selected ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    if !unaddedItems.isEmpty {
                        HStack {
                            Text("\(unaddedItems.count) bộ sẵn sàng thêm")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            Spacer()
                            Button("Thêm tất cả vào Thư viện") {
                                AudioService.shared.playUISound(.uiSelect)
                                addAllUnaddedCollections(unaddedItems)
                            }
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Theme.Colors.champagneGold.opacity(0.28))
                            .clipShape(Capsule())
                            .buttonStyle(.borderless)
                        }
                    }

                    if isLoadingCatalog && items.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(Theme.Colors.champagneGold)
                            Text("Đang tải kho bộ từ...")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.mutedLavender)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    } else if items.isEmpty {
                        EmptyStateView(
                            icon: "books.vertical",
                            title: searchText.isEmpty ? "Chưa có bộ từ khả dụng" : "Không tìm thấy bộ từ",
                            message: searchText.isEmpty
                                ? "Kho bộ từ đang được chuẩn bị."
                                : "Không có bộ từ nào khớp với \"\(searchText)\"."
                        )
                    } else {
                        ForEach(items) { collection in
                            catalogCollectionRow(collection)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                .padding(.top, Theme.Spacing.small)
                .padding(.bottom, Theme.Spacing.large)
            }
            .background(Theme.Colors.background.ignoresSafeArea())
            .navigationTitle("Bộ từ có sẵn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
            .onAppear {
                SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: modelContext)
                reloadFromContext()
            }
            .task {
                isLoadingCatalog = true
                await ForumFlashImporter.ensureCatalogSeededInBackgroundIfNeeded(container: modelContext.container)
                isLoadingCatalog = false
                reloadFromContext()
            }
        }
    }

    private func reloadFromContext() {
        let fetched = (try? modelContext.fetch(FetchDescriptor<VocabularyTopic>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        fetchedCollections = fetched
    }

    private func catalogCollectionRow(_ collection: VocabularyTopic) -> some View {
        let englishName = collection.effectiveOriginalTopicName
        let showEnglishSubtitle = englishName.caseInsensitiveCompare(collection.displayTitle) != .orderedSame

        return AppCard {
            HStack(spacing: 12) {
                CollectionThumbnailView(collection: collection, size: 46)

                VStack(alignment: .leading, spacing: 3) {
                    Text(collection.displayTitle)
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)

                    if showEnglishSubtitle {
                        Text(englishName)
                            .font(AppTypography.settingsDescription)
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    }

                    let levelCount = collection.fastStudyLevelsCount
                    Text(
                        levelCount > 1
                            ? "\(collection.fastTotalWordsCount) từ · \(levelCount) cấp"
                            : "\(collection.fastTotalWordsCount) từ"
                    )
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if collection.isAddedToLibrary {
                    Text("Đã thêm")
                        .font(AppTypography.metadataLabel)
                        .foregroundStyle(Theme.Colors.emeraldSuccess)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.Colors.emeraldSuccess.opacity(0.12))
                        .clipShape(Capsule())
                } else {
                    Button {
                        addCollectionToLibrary(collection)
                    } label: {
                        Text("Thêm bộ từ")
                            .font(AppTypography.metadataLabel)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Theme.Colors.prepBlue)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private func addCollectionToLibrary(_ collection: VocabularyTopic) {
        CollectionManagementService.addBuiltInCollectionToLibrary(collection, context: modelContext)
        reloadFromContext()
    }

    private func addAllUnaddedCollections(_ unaddedItems: [VocabularyTopic]) {
        let isUnfilteredAll = (selectedCategory == .all) && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if isUnfilteredAll {
            _ = CollectionManagementService.addAllUnaddedBuiltInCollectionsToLibrary(context: modelContext)
        } else {
            let now = Date()
            var nextOrder = (fetchedCollections.compactMap(\.sortOrder).max() ?? -1) + 1
            for col in unaddedItems {
                if col.sortOrder == nil {
                    col.sortOrder = nextOrder
                    nextOrder += 1
                }
                col.isAddedToLibrary = true
                col.isEnabledForStudy = true
                if col.words.isEmpty && !col.isForumFlashCollection {
                    SampleVocabularySeeder.ensureBuiltInWordsForCollection(col, context: modelContext)
                }
                if !col.hasCurrentCEFRSummaryCache || col.cachedTotalWordsCount == nil {
                    col.recalculateCachedSummary(now: now)
                }
            }
            try? modelContext.save()
            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true, now: now)
        }
        reloadFromContext()
    }
}

// MARK: - §1.5 Sheet Sắp xếp thứ tự Collection
public struct CollectionSortSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var orderedCollections: [VocabularyTopic]

    public init(collections: [VocabularyTopic]) {
        _orderedCollections = State(initialValue: collections)
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        orderedCollections.sort {
                            if $0.isEnabledForStudy != $1.isEnabledForStudy {
                                return $0.isEnabledForStudy && !$1.isEnabledForStudy
                            }
                            return $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending
                        }
                        persistOrder()
                    } label: {
                        HStack(spacing: 8) {
                            ScrollingoInlineIcon(
                                "line.3.horizontal.decrease.circle",
                                size: 18,
                                color: Theme.Colors.prepBlue
                            )
                            Text("Ưu tiên bộ đang bật lên đầu")
                                .font(AppTypography.settingsLabel)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        }
                    }
                }

                Section("Kéo thả để sắp xếp thứ tự") {
                    ForEach(orderedCollections) { col in
                        HStack(spacing: 12) {
                            CollectionThumbnailView(collection: col, size: 34)
                            Text(col.displayTitle)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            Spacer()
                            Text(col.isEnabledForStudy ? "Đang bật" : "Đã tắt")
                                .font(Theme.Typography.tiny)
                                .foregroundStyle(col.isEnabledForStudy ? Theme.Colors.emeraldSuccess : Theme.Colors.mutedLavender)
                        }
                    }
                    .onMove { source, destination in
                        orderedCollections.move(fromOffsets: source, toOffset: destination)
                        persistOrder()
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Sắp xếp bộ từ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
        }
    }

    private func persistOrder() {
        CollectionManagementService.persistCollectionOrder(orderedCollections, context: modelContext)
    }
}

// MARK: - Create / Edit Collection Sheet
public struct CollectionFormSheet: View {
    public enum Mode {
        case create
        case edit(VocabularyTopic)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let mode: Mode
    @State private var name: String = ""
    @State private var selectedIcon: String = "book.closed.fill"
    @State private var selectedColorHex: String = "0EA5E9"

    private let iconOptions = [
        "book.closed.fill", "star.circle.fill", "briefcase.fill",
        "laptopcomputer", "heart.fill", "airplane",
        "building.2.fill", "graduationcap.fill", "globe.asia.australia.fill"
    ]

    private let colorOptions = [
        "0EA5E9", "2563EB", "16A34A", "8B5CF6", "D7B98E", "E11D48", "18182C"
    ]

    public init(mode: Mode) {
        self.mode = mode
        if case .edit(let topic) = mode {
            _name = State(initialValue: topic.displayTitle)
            _selectedIcon = State(initialValue: topic.iconName)
            _selectedColorHex = State(initialValue: topic.colorHex)
        }
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Tên bộ từ") {
                    TextField("Tên bộ từ (VD: Nội thất)", text: $name)
                }

                Section("Biểu tượng") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                        ForEach(iconOptions, id: \.self) { icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                ScrollingoVectorGlyph(
                                    systemName: icon,
                                    size: 20,
                                    primaryColor: selectedIcon == icon ? .white : Theme.Colors.adaptivePrimaryText,
                                    accentColor: selectedIcon == icon ? Color(hex: 0xFFC800) : Theme.Colors.prepBlue
                                )
                                .frame(width: 40, height: 40)
                                .background(
                                    Circle()
                                        .fill(selectedIcon == icon ? Theme.Colors.prepBlue : Theme.Colors.adaptiveTrack)
                                )
                            }
                            .buttonStyle(.borderless)
                            .accessibilityAddTraits(selectedIcon == icon ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Màu nhận diện") {
                    HStack(spacing: 14) {
                        ForEach(colorOptions, id: \.self) { hex in
                            let color = Theme.Colors.adaptiveAccent(fromHex: hex)
                            Button {
                                selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(color)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .stroke(Theme.Colors.adaptivePrimaryText, lineWidth: selectedColorHex == hex ? 3 : 0)
                                    )
                                    .shadow(radius: selectedColorHex == hex ? 3 : 0)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Màu \(hex)")
                            .accessibilityAddTraits(selectedColorHex == hex ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(isEditMode ? "Sửa bộ từ" : "Tạo bộ từ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saveCollection()
                    }
                    .bold()
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var isEditMode: Bool {
        if case .edit = mode { return true }
        return false
    }

    private func saveCollection() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        switch mode {
        case .create:
            let existingTopics = (try? modelContext.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
            let nextOrder = (existingTopics.compactMap(\.sortOrder).max() ?? -1) + 1
            let newCollection = VocabularyTopic(
                name: trimmedName,
                iconName: selectedIcon,
                colorHex: selectedColorHex,
                isDefault: false,
                isEnabled: true,
                isInMyLibrary: true,
                sourceTypeRaw: CollectionSourceType.userCreated.rawValue,
                sortOrder: nextOrder,
                cachedTotalWordsCount: 0,
                cachedLearnedWordsCount: 0,
                cachedNewWordsCount: 0,
                cachedFamiliarWordsCount: 0,
                cachedSolidWordsCount: 0,
                cachedMasteredWordsCount: 0,
                summaryUpdatedAt: Date()
            )
            modelContext.insert(newCollection)

        case .edit(let existing):
            existing.name = trimmedName
            if existing.vietnameseTitle != nil {
                existing.vietnameseTitle = trimmedName
            }
            existing.iconName = selectedIcon
            existing.colorHex = selectedColorHex
        }

        try? modelContext.save()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
        dismiss()
    }
}

