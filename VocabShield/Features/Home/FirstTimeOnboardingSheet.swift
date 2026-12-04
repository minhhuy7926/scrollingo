import SwiftUI
import SwiftData

// MARK: - V53.0 Personalized Conversational Onboarding (Bản sắc riêng Scrollingo — Đối thoại Mèo Cam, Cá nhân hóa CEFR + Mục tiêu + Nhắc học)

public struct FirstTimeOnboardingSheet: View {
    private enum OnboardingStep: Int, CaseIterable {
        case welcome = 0
        case proficiency = 1
        case motivation = 2
        case dailyCommitment = 3
        case readyLaunch = 4
    }

    private struct LevelChoice: Identifiable {
        let id: String
        let cefrCode: String
        let bars: Int
        let title: String
        let subtitle: String
    }

    private struct FocusGoalChoice: Identifiable {
        let id: String
        let icon: String
        let tint: Color
        let title: String
        let subtitle: String
        let preferredKeywords: [String]
    }

    private struct DailyPaceChoice: Identifiable {
        let wordsPerDay: Int
        let tag: String
        let title: String
        let subtitle: String
        var id: Int { wordsPerDay }
    }

    public let isReplay: Bool
    public let collections: [VocabularyTopic]
    public let onStartCollection: (VocabularyTopic) -> Void
    public let onStartGuidedTour: ((VocabularyTopic?) -> Void)?
    public let onSkip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(QuizEngine.preferredCEFRLevelStorageKey) private var preferredCEFRRaw: String = ""
    @AppStorage(AudioService.soundEffectsStorageKey) private var soundEffectsEnabled: Bool = true

    @State private var currentPage: Int = 0
    @State private var selectedCEFRCode: String = "A1"
    @State private var selectedGoals: Set<String> = ["daily_comm"]
    @State private var selectedDailyWords: Int = 10
    @State private var reminderAuthorized: Bool = false
    @State private var selectedCollectionID: UUID?
    @State private var showingSignInSheet = false

    public init(
        isReplay: Bool = false,
        collections: [VocabularyTopic],
        onStartCollection: @escaping (VocabularyTopic) -> Void,
        onStartGuidedTour: ((VocabularyTopic?) -> Void)? = nil,
        onSkip: @escaping () -> Void
    ) {
        self.isReplay = isReplay
        self.collections = collections
        self.onStartCollection = onStartCollection
        self.onStartGuidedTour = onStartGuidedTour
        self.onSkip = onSkip
    }

    private let levelChoices: [LevelChoice] = [
        LevelChoice(id: "a1", cefrCode: "A1", bars: 1, title: "Mới bắt đầu (A1)", subtitle: "Từ vựng cơ bản nhất"),
        LevelChoice(id: "a2", cefrCode: "A2", bars: 2, title: "Giao tiếp cơ bản (A2)", subtitle: "Ghép câu hằng ngày"),
        LevelChoice(id: "b1", cefrCode: "B1", bars: 3, title: "Trung cấp vững (B1)", subtitle: "Đọc hiểu & công việc"),
        LevelChoice(id: "b2", cefrCode: "B2", bars: 4, title: "Nâng cao (B2+)", subtitle: "IELTS & học thuật")
    ]

    private let goalChoices: [FocusGoalChoice] = [
        FocusGoalChoice(id: "daily_comm", icon: "bubble.left.and.bubble.right.fill", tint: Theme.Colors.prepBlue, title: "Giao tiếp hằng ngày", subtitle: "Phản xạ tự nhiên", preferredKeywords: ["daily", "communication", "language", "family", "food"]),
        FocusGoalChoice(id: "career_tech", icon: "briefcase.fill", tint: Color(hex: 0x0EA5E9), title: "Công việc & Công nghệ", subtitle: "Đi làm & đời sống số", preferredKeywords: ["work", "business", "technology", "economy", "toeic"]),
        FocusGoalChoice(id: "academic_exam", icon: "graduationcap.fill", tint: Color(hex: 0x8B5CF6), title: "Học tập & IELTS", subtitle: "Đọc hiểu chuyên sâu", preferredKeywords: ["education", "science", "environment", "ielts", "government"]),
        FocusGoalChoice(id: "travel_culture", icon: "airplane.departure", tint: Theme.Colors.streakOrange, title: "Du lịch & Văn hóa", subtitle: "Khám phá & di chuyển", preferredKeywords: ["tourism", "travel", "cities", "culture", "transport"])
    ]

    private let paceChoices: [DailyPaceChoice] = [
        DailyPaceChoice(wordsPerDay: 5, tag: "Nhẹ nhàng", title: "5 từ / ngày", subtitle: "Khoảng 3 phút"),
        DailyPaceChoice(wordsPerDay: 10, tag: "Khuyên dùng", title: "10 từ / ngày", subtitle: "Khoảng 5 phút"),
        DailyPaceChoice(wordsPerDay: 15, tag: "Chăm chỉ", title: "15 từ / ngày", subtitle: "Khoảng 8 phút"),
        DailyPaceChoice(wordsPerDay: 20, tag: "Bứt phá", title: "20 từ / ngày", subtitle: "Khoảng 12 phút")
    ]

    private var curatedCollections: [VocabularyTopic] {
        let nonEmpty = collections.filter { $0.fastTotalWordsCount > 0 }
        let source = nonEmpty.isEmpty ? collections : nonEmpty
        let keywords = goalChoices
            .filter { selectedGoals.contains($0.id) }
            .flatMap(\.preferredKeywords)

        let ranked = source.sorted { lhs, rhs in
            let lMatch = keywords.contains(where: { lhs.name.localizedCaseInsensitiveContains($0) || lhs.displayTitle.localizedCaseInsensitiveContains($0) }) ? 0 : 1
            let rMatch = keywords.contains(where: { rhs.name.localizedCaseInsensitiveContains($0) || rhs.displayTitle.localizedCaseInsensitiveContains($0) }) ? 0 : 1
            if lMatch != rMatch { return lMatch < rMatch }
            return lhs.effectiveSortOrder < rhs.effectiveSortOrder
        }
        return Array(ranked.prefix(5))
    }

    private var selectedCollection: VocabularyTopic? {
        if let id = selectedCollectionID,
           let match = curatedCollections.first(where: { $0.id == id }) {
            return match
        }
        return curatedCollections.first
    }

    private var currentStep: OnboardingStep {
        OnboardingStep(rawValue: min(max(0, currentPage), OnboardingStep.allCases.count - 1)) ?? .welcome
    }

    private var currentMascotMood: ScrollingoMascotMood {
        switch currentStep {
        case .welcome: return .cheering
        case .proficiency: return .curious
        case .motivation: return .happy
        case .dailyCommitment: return .proud
        case .readyLaunch: return .cheering
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if currentStep != .welcome {
                    topProgressHeader
                        .padding(.horizontal, Theme.Spacing.medium)
                        .padding(.top, 10)
                        .padding(.bottom, 8)
                } else {
                    HStack {
                        ambientSoundToggleButton
                        Spacer()
                        Button {
                            AudioService.shared.playUISound(.uiTap)
                            AudioService.shared.stopOnboardingAmbientLoop()
                            onSkip()
                        } label: {
                            Text(isReplay ? "Đóng" : "Bỏ qua")
                                .font(AppTypography.secondaryButton)
                                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("OnboardingTopSkipButton")
                    }
                    .padding(.horizontal, Theme.Spacing.medium)
                    .padding(.top, 8)
                }

                ScrollView(showsIndicators: false) {
                    Group {
                        switch currentStep {
                        case .welcome:
                            welcomeStepView
                        case .proficiency:
                            proficiencyStepView
                        case .motivation:
                            motivationStepView
                        case .dailyCommitment:
                            dailyCommitmentStepView
                        case .readyLaunch:
                            readyLaunchStepView
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.medium)
                    .padding(.bottom, 20)
                }

                bottomBar
            }
            .background(Theme.Colors.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear {
                if !preferredCEFRRaw.isEmpty {
                    selectedCEFRCode = preferredCEFRRaw
                }
                selectedDailyWords = DailyGoalAndStreakService.currentDailyWordGoal()
                if selectedCollectionID == nil {
                    selectedCollectionID = curatedCollections.first?.id
                }
                AudioService.shared.startOnboardingAmbientLoop()
            }
            .onDisappear {
                AudioService.shared.stopOnboardingAmbientLoop()
            }
            .onChange(of: soundEffectsEnabled) { _, enabled in
                if enabled {
                    AudioService.shared.startOnboardingAmbientLoop()
                    AudioService.shared.playUISound(.uiSelect)
                } else {
                    AudioService.shared.stopOnboardingAmbientLoop()
                }
            }
            .onChange(of: selectedGoals) { _, _ in
                selectedCollectionID = curatedCollections.first?.id
            }
        }
        .interactiveDismissDisabled(!isReplay)
        .sheet(isPresented: $showingSignInSheet) {
            AccountSignInSheet()
        }
    }

    // MARK: - Top Progress Header

    private var ambientSoundToggleButton: some View {
        Button {
            soundEffectsEnabled.toggle()
        } label: {
            ScrollingoInlineIcon(
                soundEffectsEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                size: 15,
                color: soundEffectsEnabled ? Theme.Colors.prepBlue : Theme.Colors.adaptiveSecondaryText
            )
            .frame(width: 34, height: 34)
            .background(Theme.Colors.surface)
            .clipShape(Circle())
            .overlay(Circle().stroke(Theme.Colors.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(soundEffectsEnabled ? "Tắt âm thanh" : "Bật âm thanh")
    }

    private var topProgressHeader: some View {
        HStack(spacing: 10) {
            Button {
                AudioService.shared.playUISound(.uiTap)
                moveToStep(currentPage - 1)
            } label: {
                ScrollingoInlineIcon(
                    "arrow.left",
                    size: 16,
                    color: Theme.Colors.adaptiveSecondaryText
                )
                .frame(width: 36, height: 36)
                .background(Theme.Colors.surface)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.Colors.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("OnboardingBackButton")

            GeometryReader { geo in
                let ratio = CGFloat(currentPage) / CGFloat(max(1, OnboardingStep.allCases.count - 1))
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.Colors.adaptiveTrack)
                    Capsule()
                        .fill(Theme.Colors.learningGreen)
                        .frame(width: max(14, geo.size.width * ratio))
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: currentPage)
                }
            }
            .frame(height: 10)

            ambientSoundToggleButton

            Button {
                AudioService.shared.playUISound(.uiTap)
                AudioService.shared.stopOnboardingAmbientLoop()
                onSkip()
            } label: {
                Text(isReplay ? "Đóng" : "Bỏ qua")
                    .font(AppTypography.custom(.notoSansSemiBold, size: 15, relativeTo: .subheadline))
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("OnboardingTopSkipButton")
        }
    }

    // MARK: - Mascot Prompt Header

    private func mascotSpeechHeader(message: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ScrollingoMascotView(width: 72, mood: currentMascotMood, interactive: true)

            Text(message)
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.4)
                )
        }
        .padding(.top, 4)
    }

    // MARK: - Step 0: Welcome

    private var welcomeStepView: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 24)

            ZStack {
                Circle()
                    .fill(Theme.Colors.prepBlueTint)
                    .frame(width: 162, height: 162)
                ScrollingoMascotView(width: 132, mood: .cheering, interactive: true)
            }

            VStack(spacing: 8) {
                Text("Scrollingo")
                    .font(AppTypography.brandIntroTitle)
                    .foregroundStyle(Theme.Colors.prepBlue)

                Text("Mỗi ngày vài phút, nhớ từ thật lâu.")
                    .font(AppTypography.primaryMeaning)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }

            VStack(spacing: 10) {
                welcomeFeaturePill(icon: "sparkles", tint: Theme.Colors.prepBlue, text: "Học mới kết hợp ôn cũ")
                welcomeFeaturePill(icon: "mic.fill", tint: Theme.Colors.learningGreen, text: "Phát âm IPA & Lật thẻ 3D")
                welcomeFeaturePill(icon: "shield.lefthalf.filled", tint: Theme.Colors.streakOrange, text: "Mở khóa app bằng từ vựng")
            }
            .padding(.top, 4)

            Spacer(minLength: 16)
        }
    }

    private func welcomeFeaturePill(icon: String, tint: Color, text: String) -> some View {
        HStack(spacing: 12) {
            ScrollingoInlineIcon(
                icon,
                size: 16,
                color: tint,
                accentColor: Theme.Colors.champagneGold
            )
            .frame(width: 34, height: 34)
            .background(tint.opacity(0.14))
            .clipShape(Circle())

            Text(text)
                .font(AppTypography.settingsLabel)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
        )
    }

    // MARK: - Step 1: Proficiency

    private var proficiencyStepView: some View {
        VStack(alignment: .leading, spacing: 16) {
            mascotSpeechHeader(message: "Trình độ tiếng Anh hiện tại của bạn?")

            VStack(spacing: 10) {
                ForEach(levelChoices) { item in
                    let isSelected = (selectedCEFRCode == item.cefrCode)
                    Button {
                        selectedCEFRCode = item.cefrCode
                        AudioService.shared.playUISound(.uiSelect)
                    } label: {
                        HStack(spacing: 14) {
                            signalBarsIcon(activeBars: item.bars, tint: isSelected ? Theme.Colors.prepBlue : Theme.Colors.adaptiveSecondaryText)
                                .frame(width: 32, height: 26)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(AppTypography.settingsLabel)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Text(item.subtitle)
                                    .font(AppTypography.settingsDescription)
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer(minLength: 4)
                        }
                        .padding(15)
                        .background(isSelected ? Theme.Colors.prepBlueTint.opacity(0.6) : Theme.Colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(isSelected ? Theme.Colors.prepBlue : Theme.Colors.cardBorder, lineWidth: isSelected ? 2.2 : 1.3)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func signalBarsIcon(activeBars: Int, tint: Color) -> some View {
        HStack(alignment: .bottom, spacing: 3.5) {
            ForEach(1...4, id: \.self) { bar in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(bar <= activeBars ? tint : Theme.Colors.adaptiveTrack)
                    .frame(width: 5, height: CGFloat(6 + bar * 4))
            }
        }
    }

    // MARK: - Step 2: Motivation & Focus Topics

    private var motivationStepView: some View {
        VStack(alignment: .leading, spacing: 16) {
            mascotSpeechHeader(message: "Bạn muốn học nhóm từ nào trước?")

            VStack(spacing: 10) {
                ForEach(goalChoices) { item in
                    let isSelected = selectedGoals.contains(item.id)
                    Button {
                        if isSelected && selectedGoals.count > 1 {
                            selectedGoals.remove(item.id)
                        } else {
                            selectedGoals.insert(item.id)
                        }
                        AudioService.shared.playUISound(.uiSelect)
                    } label: {
                        HStack(spacing: 14) {
                            ScrollingoInlineIcon(
                                item.icon,
                                size: 20,
                                color: item.tint,
                                accentColor: Theme.Colors.champagneGold
                            )
                            .frame(width: 42, height: 42)
                            .background(item.tint.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Text(item.subtitle)
                                    .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }

                            Spacer(minLength: 4)

                            ScrollingoInlineIcon(
                                isSelected ? "checkmark.square.fill" : "square",
                                size: 20,
                                color: isSelected ? Theme.Colors.prepBlue : Theme.Colors.adaptiveSecondaryText.opacity(0.45),
                                accentColor: isSelected ? .white : Theme.Colors.adaptiveSecondaryText.opacity(0.35)
                            )
                        }
                        .padding(14)
                        .background(isSelected ? Theme.Colors.prepBlueTint.opacity(0.55) : Theme.Colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(isSelected ? Theme.Colors.prepBlue : Theme.Colors.cardBorder, lineWidth: isSelected ? 2 : 1.3)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Step 3: Daily Commitment & Habit Reminder

    private var dailyCommitmentStepView: some View {
        VStack(alignment: .leading, spacing: 16) {
            mascotSpeechHeader(message: "Chọn mục tiêu mỗi ngày nhé!")

            VStack(spacing: 10) {
                ForEach(paceChoices) { pace in
                    let isSelected = (selectedDailyWords == pace.wordsPerDay)
                    Button {
                        selectedDailyWords = pace.wordsPerDay
                        AudioService.shared.playUISound(.uiSelect)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(pace.title)
                                    .font(AppTypography.custom(.montserratSemiBold, size: 16.5, relativeTo: .headline))
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                Text(pace.subtitle)
                                    .font(AppTypography.custom(.notoSansMedium, size: 12.5, relativeTo: .caption))
                                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                            }

                            Spacer()

                            Text(pace.tag)
                                .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption))
                                .foregroundStyle(isSelected ? .white : Theme.Colors.prepBlue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(isSelected ? Theme.Colors.prepBlue : Theme.Colors.prepBlueTint)
                                .clipShape(Capsule())
                        }
                        .padding(15)
                        .background(isSelected ? Theme.Colors.prepBlueTint.opacity(0.55) : Theme.Colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(isSelected ? Theme.Colors.prepBlue : Theme.Colors.cardBorder, lineWidth: isSelected ? 2.2 : 1.3)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                AudioService.shared.playUISound(.uiTap)
                Task {
                    let granted = await NotificationScheduler.shared.requestAuthorization()
                    await MainActor.run {
                        reminderAuthorized = granted
                        if granted {
                            AudioService.shared.playUISound(.uiSelect)
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    ScrollingoInlineIcon(
                        reminderAuthorized ? "bell.badge.fill" : "bell.fill",
                        size: 18,
                        color: reminderAuthorized ? Theme.Colors.learningGreenDepth : Theme.Colors.streakOrange,
                        accentColor: Theme.Colors.champagneGold
                    )
                    .frame(width: 38, height: 38)
                    .background(reminderAuthorized ? Theme.Colors.learningGreenTint : Theme.Colors.streakOrangeTint)
                    .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(reminderAuthorized ? "Đã bật nhắc học" : "Bật nhắc giữ chuỗi")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14.5, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Text("Nhắc nhẹ Sáng · Trưa · Tối")
                            .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption))
                            .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    }

                    Spacer()

                    ScrollingoInlineIcon(
                        reminderAuthorized ? "checkmark.circle.fill" : "chevron.right",
                        size: 16,
                        color: reminderAuthorized ? Theme.Colors.learningGreen : Theme.Colors.adaptiveSecondaryText
                    )
                }
                .padding(14)
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Step 4: Ready & Starter Collection

    private var readyLaunchStepView: some View {
        VStack(alignment: .leading, spacing: 16) {
            mascotSpeechHeader(message: "Chọn bộ từ đầu tiên để bắt đầu:")

            HStack(spacing: 10) {
                summaryChip(icon: "chart.bar.fill", label: "Cấp \(selectedCEFRCode)", tint: Theme.Colors.prepBlue)
                summaryChip(icon: "flame.fill", label: "\(selectedDailyWords) từ / ngày", tint: Theme.Colors.streakOrange)
            }

            if !curatedCollections.isEmpty {
                VStack(spacing: 9) {
                    ForEach(curatedCollections, id: \.id) { col in
                        let isSelected = (selectedCollection?.id == col.id)
                        Button {
                            selectedCollectionID = col.id
                            AudioService.shared.playUISound(.uiSelect)
                        } label: {
                            HStack(spacing: 12) {
                                CollectionThumbnailView(collection: col, size: 42)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(col.displayTitle)
                                        .font(AppTypography.cardTopicTitle)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text("\(col.fastTotalWordsCount) mục từ")
                                        .font(AppTypography.metadataLabel)
                                        .foregroundStyle(Theme.Colors.prepBlue)
                                }

                                Spacer()

                                ScrollingoInlineIcon(
                                    isSelected ? "checkmark.circle.fill" : "circle",
                                    size: 22,
                                    color: isSelected ? Theme.Colors.learningGreen : Theme.Colors.adaptiveSecondaryText.opacity(0.4)
                                )
                            }
                            .padding(12)
                            .background(Theme.Colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(isSelected ? Theme.Colors.learningGreen : Theme.Colors.cardBorder, lineWidth: isSelected ? 2 : 1.2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func summaryChip(icon: String, label: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            ScrollingoInlineIcon(icon, size: 14, color: tint, accentColor: Theme.Colors.champagneGold)
            Text(label)
                .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote))
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
        )
    }

    // MARK: - Bottom Action Bar

    private var bottomBar: some View {
        VStack(spacing: 10) {
            switch currentStep {
            case .welcome:
                Button {
                    AudioService.shared.playUISound(.stepAdvance)
                    moveToStep(1)
                } label: {
                    Text("Bắt đầu thiết lập")
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.learningGreen,
                        depthColor: Theme.Colors.learningGreenDepth,
                        cornerRadius: 16,
                        depthHeight: 4
                    )
                )
                .accessibilityIdentifier("OnboardingNextButton")

                if !isReplay {
                    Button {
                        AudioService.shared.playUISound(.uiTap)
                        showingSignInSheet = true
                    } label: {
                        Text("Tôi đã có tài khoản")
                            .font(AppTypography.secondaryButton)
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .frame(maxWidth: .infinity, minHeight: 46)
                    }
                    .buttonStyle(
                        Tactile3DButtonStyle(
                            fillColor: Theme.Colors.surface,
                            depthColor: Theme.Colors.tactileBorderBottom,
                            borderColor: Theme.Colors.cardBorder,
                            cornerRadius: 16,
                            depthHeight: 3
                        )
                    )
                    .accessibilityIdentifier("OnboardingSignInButton")
                }

            case .proficiency, .motivation, .dailyCommitment:
                Button {
                    AudioService.shared.playUISound(.stepAdvance)
                    moveToStep(currentPage + 1)
                } label: {
                    Text(currentStep == .dailyCommitment ? "Tôi quyết tâm" : "Tiếp tục")
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.prepBlue,
                        depthColor: Theme.Colors.prepBlueDepth,
                        cornerRadius: 16,
                        depthHeight: 4
                    )
                )
                .accessibilityIdentifier("OnboardingNextButton")

            case .readyLaunch:
                Button {
                    AudioService.shared.stopOnboardingAmbientLoop()
                    AudioService.shared.playUISound(.mascotCheer)
                    applySelections()
                    if isReplay {
                        onSkip()
                    } else if let chosen = selectedCollection {
                        onStartCollection(chosen)
                    } else {
                        onSkip()
                    }
                } label: {
                    Text(isReplay ? "Lưu thiết lập" : "Học bài đầu tiên ngay")
                        .font(AppTypography.primaryButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.learningGreen,
                        depthColor: Theme.Colors.learningGreenDepth,
                        cornerRadius: 16,
                        depthHeight: 4
                    )
                )
                .accessibilityIdentifier("OnboardingStartButton")

                if let onStartGuidedTour {
                    Button {
                        AudioService.shared.stopOnboardingAmbientLoop()
                        AudioService.shared.playUISound(.uiTap)
                        applySelections()
                        onStartGuidedTour(isReplay ? nil : selectedCollection)
                    } label: {
                        Text("Vào Trang chủ")
                            .font(AppTypography.secondaryButton)
                            .foregroundStyle(Theme.Colors.prepBlue)
                            .frame(maxWidth: .infinity, minHeight: 42)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("OnboardingStartCollectionDirectButton")
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.medium)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .background(Theme.Colors.surface.shadow(color: .black.opacity(0.05), radius: 8, y: -2))
    }

    private func applySelections() {
        preferredCEFRRaw = selectedCEFRCode
        DailyGoalAndStreakService.setDailyWordGoal(selectedDailyWords)
        DailyGoalAndStreakService.setDailyNewWordsLimit(max(10, selectedDailyWords))
    }

    private func moveToStep(_ target: Int) {
        let clamped = min(max(0, target), OnboardingStep.allCases.count - 1)
        let movingForward = clamped > currentPage
        if reduceMotion {
            currentPage = clamped
        } else {
            withAnimation(.easeInOut(duration: 0.22)) {
                currentPage = clamped
            }
        }
        if movingForward && clamped > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                AudioService.shared.playSoundEffect(.bubblePop)
            }
        }
    }
}
