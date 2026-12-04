import SwiftUI
import SwiftData
#if canImport(FamilyControls)
import FamilyControls
#endif
#if canImport(ManagedSettings)
import ManagedSettings
#endif

private struct SetScrollingoTabBarHiddenKey: EnvironmentKey {
    static let defaultValue: (Bool) -> Void = { _ in }
}

public extension EnvironmentValues {
    var setScrollingoTabBarHidden: (Bool) -> Void {
        get { self[SetScrollingoTabBarHiddenKey.self] }
        set { self[SetScrollingoTabBarHiddenKey.self] = newValue }
    }

    var setVocabShieldTabBarHidden: (Bool) -> Void {
        get { setScrollingoTabBarHidden }
        set { setScrollingoTabBarHidden = newValue }
    }
}

public struct MainTabView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \AppLimitRule.createdAt) private var rules: [AppLimitRule]
    @ObservedObject private var coordinator = ScreenTimeMonitoringCoordinator.shared
    @ObservedObject private var emergencyManager = EmergencyExitManager.shared
    @ObservedObject private var tourController = GuidedTourController.shared
    @ObservedObject private var accountManager = AccountSessionManager.shared
    @ObservedObject private var onboardingStore = ScrollingoOnboardingStore.shared
    @Query(sort: \VocabularyTopic.createdAt, order: .forward) private var collections: [VocabularyTopic]

    @State private var isTabBarHidden: Bool = false
    @State private var lastObservedOwnerId: String = AccountSessionManager.shared.currentAccount.id
    @State private var hasEvaluatedInitialOnboarding: Bool = false

    @State private var selectedTab: AppTab = {
        if CommandLine.arguments.contains("-tab_practice") { return .practice }
        if CommandLine.arguments.contains("-tab_limits") { return .limits }
        if CommandLine.arguments.contains("-tab_settings") { return .settings }
        return .home
    }()

    public init() {}

    private func challengeQuizWords(count: Int) -> [VocabularyWord] {
        QuizEngine.fetchWordsForShieldUnlock(context: modelContext, count: count)
    }

    private var isSuppressedLaunchForAutoOnboarding: Bool {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return true
        }
        let suppressingFlags = [
            "-open_quiz",
            "-test_quiz",
            "-test_quiz_finish",
            "-test_open_challenge",
            "-open_guided_tour",
            "-open_quick_audio_review",
            "-open_avatar_editor",
            "-open_auth",
            "-open_word_intro",
            "-open_word_detail",
            "-tab_home",
            "-scroll_home_collections",
            "-open_first_forumflash_collection",
            "-tab_practice",
            "-tab_limits",
            "-tab_settings"
        ]
        return suppressingFlags.contains { CommandLine.arguments.contains($0) }
    }

    private var onboardingPresentationBinding: Binding<Bool> {
        Binding(
            get: {
                onboardingStore.isPresentingAnyOnboarding && coordinator.activeQuizChallenge == nil
            },
            set: { newValue in
                if !newValue && onboardingStore.isPresentingAnyOnboarding {
                    onboardingStore.skipOnboarding(
                        for: accountManager.currentAccount.id,
                        isReplay: onboardingStore.isPresentingReplayOnboarding
                    )
                }
            }
        )
    }

    @ViewBuilder
    private var onboardingSheetContent: some View {
        FirstTimeOnboardingSheet(
            isReplay: onboardingStore.isPresentingReplayOnboarding,
            collections: collections.filter { $0.fastTotalWordsCount > 0 || $0.isBuiltIn },
            onStartCollection: { chosen in
                let ownerId = accountManager.currentAccount.id
                let wasReplay = onboardingStore.isPresentingReplayOnboarding
                if !wasReplay {
                    CollectionManagementService.addBuiltInCollectionToLibrary(chosen, context: modelContext)
                    CollectionManagementService.setCollectionStudyEnabled(chosen, enabled: true, context: modelContext)
                }
                onboardingStore.completeOnboarding(for: ownerId, isReplay: wasReplay)
                if !wasReplay {
                    selectedTab = .home
                    Task { _ = await NotificationScheduler.shared.requestAuthorization() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: chosen.id)
                    }
                }
            },
            onStartGuidedTour: { chosen in
                let ownerId = accountManager.currentAccount.id
                let wasReplay = onboardingStore.isPresentingReplayOnboarding
                if !wasReplay, let chosen {
                    CollectionManagementService.addBuiltInCollectionToLibrary(chosen, context: modelContext)
                    CollectionManagementService.setCollectionStudyEnabled(chosen, enabled: true, context: modelContext)
                }
                onboardingStore.completeOnboarding(for: ownerId, isReplay: wasReplay)
                selectedTab = .home
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    tourController.startOverviewTour(
                        for: ownerId,
                        startingAt: .homeHeroOverview,
                        isReplay: wasReplay
                    )
                }
            },
            onSkip: {
                let ownerId = accountManager.currentAccount.id
                let wasReplay = onboardingStore.isPresentingReplayOnboarding
                onboardingStore.skipOnboarding(for: ownerId, isReplay: wasReplay)
                if !wasReplay {
                    Task { _ = await NotificationScheduler.shared.requestAuthorization() }
                }
            }
        )
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Banner nổi toàn cục khi có ứng dụng đang bị Shield chờ làm bài từ vựng (§5.3 & §6.2)
            if !coordinator.pendingChallenges.isEmpty {
                pendingChallengeGlobalBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ZStack {
                HomeView()
                    .environment(\.setScrollingoTabBarHidden, { hidden in
                        isTabBarHidden = hidden
                    })
                    .opacity(selectedTab == .home ? 1 : 0)
                    .allowsHitTesting(selectedTab == .home)
                    .accessibilityHidden(selectedTab != .home)
                    .zIndex(selectedTab == .home ? 1 : 0)

                PracticeHubView(
                    onSwitchToHomeStudy: {
                        selectedTab = .home
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: nil)
                        }
                    }
                )
                .opacity(selectedTab == .practice ? 1 : 0)
                .allowsHitTesting(selectedTab == .practice)
                .accessibilityHidden(selectedTab != .practice)
                .zIndex(selectedTab == .practice ? 1 : 0)

                LimitsView()
                    .opacity(selectedTab == .limits ? 1 : 0)
                    .allowsHitTesting(selectedTab == .limits)
                    .accessibilityHidden(selectedTab != .limits)
                    .zIndex(selectedTab == .limits ? 1 : 0)

                SettingsView()
                    .opacity(selectedTab == .settings ? 1 : 0)
                    .allowsHitTesting(selectedTab == .settings)
                    .accessibilityHidden(selectedTab != .settings)
                    .zIndex(selectedTab == .settings ? 1 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if !isTabBarHidden {
                luxuryBottomBar
            }
        }
        .fullScreenCover(
            isPresented: onboardingPresentationBinding,
            onDismiss: {
                if onboardingStore.isPresentingAnyOnboarding && coordinator.activeQuizChallenge == nil {
                    onboardingStore.skipOnboarding(
                        for: accountManager.currentAccount.id,
                        isReplay: onboardingStore.isPresentingReplayOnboarding
                    )
                }
                VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            }
        ) {
            onboardingSheetContent
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .overlayPreferenceValue(GuidedTourTargetPreferenceKey.self) { anchors in
            if tourController.isRunning, let step = tourController.currentStep {
                GuidedTourOverlayView(
                    step: step,
                    totalSteps: tourController.totalSteps,
                    canGoBack: tourController.canGoBack,
                    isLastStep: tourController.isLastStep,
                    anchors: anchors,
                    onPrevious: {
                        tourController.previousStep()
                    },
                    onNextOrComplete: {
                        let wasLastStep = tourController.isLastStep
                        let wasReplay = tourController.isReplayMode
                        tourController.advanceStep()
                        if wasLastStep && !wasReplay {
                            Task { _ = await NotificationScheduler.shared.requestAuthorization() }
                        }
                    },
                    onSkip: {
                        let wasReplay = tourController.isReplayMode
                        tourController.skipTour()
                        if !wasReplay {
                            Task { _ = await NotificationScheduler.shared.requestAuthorization() }
                        }
                    }
                )
                .zIndex(999)
            }
        }
        .onChange(of: tourController.requestedTab) { _, targetTab in
            if let targetTab, selectedTab != targetTab {
                selectedTab = targetTab
            }
        }
        .onChange(of: tourController.stateVersion) { _, _ in
            if tourController.isRunning,
               let targetTab = tourController.currentStep?.targetTab,
               selectedTab != targetTab {
                selectedTab = targetTab
            }
        }
        .onChange(of: selectedTab) { _, newTab in
            if newTab != .home {
                isTabBarHidden = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .scrollingoAccountDidChange)) { _ in
            let currentOwner = accountManager.currentAccount.id
            let ownerChanged = (currentOwner != lastObservedOwnerId)
            if ownerChanged {
                lastObservedOwnerId = currentOwner
                ScrollingoOnboardingStore.shared.resetTransientPresentationState()
                tourController.resetTransientState()
            }
            if accountManager.currentAccount.provider != .guest {
                ScrollingoCloudSyncService.shared.scheduleAutoSyncIfEligible(
                    context: modelContext,
                    reason: .accountSignedIn,
                    force: true
                )
            }
        }
        .task(id: accountManager.currentAccount.id) {
            if CommandLine.arguments.contains("-open_onboarding") {
                if !hasEvaluatedInitialOnboarding {
                    hasEvaluatedInitialOnboarding = true
                    onboardingStore.isPresentingAutoOnboarding = true
                }
                return
            }
            let delayMs: UInt64 = hasEvaluatedInitialOnboarding ? 450 : 150
            try? await Task.sleep(nanoseconds: delayMs * 1_000_000)
            guard !Task.isCancelled,
                  coordinator.activeQuizChallenge == nil,
                  !tourController.isRunning,
                  !onboardingStore.isPresentingAnyOnboarding else {
                return
            }
            hasEvaluatedInitialOnboarding = true
            if collections.isEmpty {
                SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: modelContext)
            }
            let hasRealActivity = ScrollingoOnboardingStore.hasRealUserLearningActivity(in: modelContext)
            onboardingStore.evaluateInitialEligibility(
                ownerId: accountManager.currentAccount.id,
                hasExistingAccountData: hasRealActivity,
                isTestLaunch: isSuppressedLaunchForAutoOnboarding
            )
        }
        .fullScreenCover(item: $coordinator.activeQuizChallenge) { challenge in
            QuizView(
                words: challengeQuizWords(count: max(1, challenge.requiredQuestionCount)),
                customRewardSeconds: challenge.rewardDurationSeconds,
                challenge: challenge,
                onStartFirstLesson: {
                    coordinator.activeQuizChallenge = nil
                    selectedTab = .home
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: nil)
                    }
                }
            )
        }
        .onAppear {
            let isExplicitTabLaunch = CommandLine.arguments.contains("-tab_practice")
                || CommandLine.arguments.contains("-tab_limits")
                || CommandLine.arguments.contains("-tab_settings")
            let shouldAutoOpen = !isExplicitTabLaunch || CommandLine.arguments.contains("-test_open_challenge")
            SharedScreenTimeStore.shared.recordEvent(
                name: "APP_BECAME_ACTIVE",
                details: "source=onAppear autoOpen=\(shouldAutoOpen)"
            )
            coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: shouldAutoOpen)
            ScrollingoCloudSyncService.shared.scheduleAutoSyncIfEligible(
                context: modelContext,
                reason: .appLaunch,
                force: false
            )
            if CommandLine.arguments.contains("-open_guided_tour") {
                var requestedStep: GuidedTourTargetID = .homeHeroOverview
                if CommandLine.arguments.contains("-tour_step_limits") {
                    requestedStep = .limitsFocusShield
                } else if CommandLine.arguments.contains("-tour_step_settings") {
                    requestedStep = .settingsReplayGuide
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    tourController.startOverviewTour(
                        for: accountManager.currentAccount.id,
                        startingAt: requestedStep,
                        isReplay: true
                    )
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                // §4.2: Khi Scrollingo chuyển sang foreground (từ thông báo hoặc App Switcher):
                // Đọc PendingVocabularyChallenge -> xác định AppLimitRule -> mở thẳng màn hình Quiz 3 câu, không dừng ở Home Dashboard.
                let isExplicitTabLaunch = CommandLine.arguments.contains("-tab_practice")
                    || CommandLine.arguments.contains("-tab_limits")
                    || CommandLine.arguments.contains("-tab_settings")
                SharedScreenTimeStore.shared.recordEvent(
                    name: "APP_BECAME_ACTIVE",
                    details: "source=scenePhaseActive"
                )
                coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: !isExplicitTabLaunch)
            } else if newPhase == .background {
                ScrollingoCloudSyncService.shared.scheduleAutoSyncIfEligible(
                    context: modelContext,
                    reason: .appBackgrounded,
                    force: true
                )
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .scrollingoOpenChallenge)) { _ in
            coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: true)
            if coordinator.activeQuizChallenge == nil, let first = coordinator.pendingChallenges.first {
                coordinator.beginQuiz(for: first)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .scrollingoOpenWordDetail)) { _ in
            selectedTab = .home
        }
        .onReceive(NotificationCenter.default.publisher(for: .scrollingoStartDueReviewFromNotification)) { _ in
            selectedTab = .home
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard let route = ScrollingoDeepLinkRouter.parse(url) else { return }
        switch route {
        case .home:
            selectedTab = .home
        case .limits:
            selectedTab = .limits
        case .settings:
            selectedTab = .settings
        case .widgetSetup:
            selectedTab = .home
        case .study:
            selectedTab = .home
            NotificationCenter.default.post(name: .scrollingoStartFirstNewWordLesson, object: nil)
        case .quickAudio:
            selectedTab = .practice
        case .challenge:
            coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: true)
            if coordinator.activeQuizChallenge == nil, let first = coordinator.pendingChallenges.first {
                coordinator.beginQuiz(for: first)
            }
        case .word(let wordId, let term):
            selectedTab = .home
            var info: [String: Any] = [:]
            if let wordId { info["wordId"] = wordId }
            if let term { info["term"] = term }
            NotificationCenter.default.post(name: .scrollingoOpenWordDetail, object: nil, userInfo: info)
        }
    }

    // MARK: - Global Pending Challenge Banner (§5.3 & §6.2)
    private var pendingChallengeGlobalBanner: some View {
        let questionCount = coordinator.pendingChallenges.first?.requiredQuestionCount
            ?? SharedScreenTimeStore.shared.shieldQuizQuestionCount
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ScrollingoVectorGlyph(
                    systemName: "lock.shield.fill",
                    size: 18,
                    primaryColor: Theme.Colors.champagneGold,
                    accentColor: .white
                )

                Text(coordinator.pendingChallenges.count == 1
                     ? "Ứng dụng đã đạt giới hạn — Hoàn thành \(questionCount) từ để mở khóa"
                     : "Có \(coordinator.pendingChallenges.count) ứng dụng đang bị khóa — Chọn ứng dụng cần mở")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.ivoryWhite)

                Spacer()

                if emergencyManager.canActivateEmergency() {
                    Button {
                        _ = emergencyManager.activateEmergency()
                        coordinator.refreshPendingChallenges(rules: rules)
                    } label: {
                        Text("Thoát khẩn cấp")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2))
                            .foregroundStyle(Theme.Colors.ivoryWhite.opacity(0.9))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            ForEach(coordinator.pendingChallenges) { challenge in
                HStack(spacing: 10) {
                    #if canImport(FamilyControls) && canImport(ManagedSettings)
                    if let token = challenge.applicationToken {
                        Label(token)
                            .labelStyle(.iconOnly)
                            .frame(width: 28, height: 28)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                        Label(token)
                            .labelStyle(.titleOnly)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.ivoryWhite)
                            .lineLimit(1)
                    } else {
                        Text(challenge.appDisplayName)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                            .foregroundStyle(Theme.Colors.ivoryWhite)
                            .lineLimit(1)
                    }
                    #else
                    Text(challenge.appDisplayName)
                        .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Theme.Colors.ivoryWhite)
                        .lineLimit(1)
                    #endif

                    Text("• +\(max(1, challenge.rewardDurationSeconds / 60)) phút")
                        .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption))
                        .foregroundStyle(Theme.Colors.champagneGold)

                    Spacer()

                    Button {
                        coordinator.beginQuiz(for: challenge)
                    } label: {
                        HStack(spacing: 4) {
                            ScrollingoInlineIcon("play.fill", size: 10, color: .white)
                            Text("Làm bài để mở khóa")
                                .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.Colors.learningGreen)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.Colors.prepBlueDepth)
    }

    // MARK: - EdTech Floating 4-Tab Bottom Bar
    private var luxuryBottomBar: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                tabBarButton(for: tab)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Theme.Colors.surface)
        )
        .overlay(
            Capsule()
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, y: 4)
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    private func scrollingoTabKind(for tab: AppTab) -> ScrollingoTabKind {
        switch tab {
        case .home: return .home
        case .practice: return .practice
        case .limits: return .limits
        case .settings: return .settings
        }
    }

    private func tabBarButton(for tab: AppTab) -> some View {
        let isSelected = (selectedTab == tab)
        return Button {
            guard selectedTab != tab else { return }
            AudioService.shared.playUISound(.uiTap)
            selectedTab = tab
        } label: {
            VStack(spacing: 3) {
                ScrollingoTabIcon(
                    tabKind: scrollingoTabKind(for: tab),
                    isSelected: isSelected,
                    size: 27
                )
                .frame(height: 30)

                Text(tab.title)
                    .font(AppTypography.custom(isSelected ? .notoSansSemiBold : .notoSansSemiBold, size: 11, relativeTo: .caption2))
                    .foregroundStyle(
                        isSelected
                            ? Theme.Colors.prepBlue
                            : Theme.Colors.adaptiveSecondaryText
                    )
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .background(
                Capsule()
                    .fill(isSelected ? Theme.Colors.prepBlueTint : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
