import SwiftUI
import SwiftData
import AuthenticationServices
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(UIKit)
import UIKit
#endif

private enum SettingsSheetRoute: Identifiable {
    case privacySummary
    case account(AccountSignInSheet.AuthRoute?)

    var id: String {
        switch self {
        case .privacySummary: return "privacySummary"
        case .account: return "account"
        }
    }
}

private enum SettingsConfirmationRoute: Identifiable {
    case signOut
    case deleteAccount

    var id: String {
        switch self {
        case .signOut: return "signOut"
        case .deleteAccount: return "deleteAccount"
        }
    }

    var title: String {
        switch self {
        case .signOut: return "Đăng xuất tài khoản?"
        case .deleteAccount: return "Xóa tài khoản vĩnh viễn?"
        }
    }

    var messageText: String {
        switch self {
        case .signOut:
            return "Mọi bộ từ, từ tự thêm và tiến độ học của tài khoản hiện tại sẽ được lưu riêng và khôi phục nguyên vẹn khi bạn đăng nhập lại."
        case .deleteAccount:
            return "Hành động này không thể hoàn tác. Toàn bộ lịch sử học tập, bộ từ tự tạo, ảnh đại diện và hồ sơ tài khoản sẽ bị xóa sạch."
        }
    }
}

/// Trang Cài đặt & Hồ sơ học tập Scrollingo (V47.0 Consumer-Focused):
/// - Gọn nhẹ, phân nhóm rõ ràng cho người dùng phổ thông (loại bỏ trùng lặp với Trang chủ / Giới hạn và thuật ngữ kỹ thuật).
/// - Mọi số liệu lấy 100% từ SwiftData qua `VocabularyStatisticsService`.
/// - Cấu trúc subview cụ thể ngăn tràn stack `DecodedMetadataBuilder` trên iPhone thật.
public struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [NotificationPreference]
    @ObservedObject private var statsService = VocabularyStatisticsService.shared
    @ObservedObject private var accountManager = AccountSessionManager.shared
    @ObservedObject private var onboardingStore = ScrollingoOnboardingStore.shared
    @ObservedObject private var tourController = GuidedTourController.shared

    @AppStorage("userDisplayName") private var userDisplayName: String = "Người học Scrollingo"
    @AppStorage("newWordsPerSessionLimit") private var newWordsPerSessionLimit: Int = 5
    @AppStorage(DailyGoalAndStreakService.dailyWordGoalKey) private var dailyWordGoal: Int = DailyGoalAndStreakService.defaultDailyWordGoal
    @AppStorage(DailyGoalAndStreakService.dailyNewWordsLimitKey) private var dailyNewWordsLimit: Int = DailyGoalAndStreakService.defaultDailyNewWordsLimit
    @AppStorage(DailyGoalAndStreakService.streakFreezeEnabledKey) private var streakFreezeEnabled: Bool = true
    @AppStorage(PronunciationAccent.preferredAccentStorageKey) private var preferredAccentRaw: String = PronunciationAccent.us.rawValue
    @AppStorage("showIPADuringQuiz") private var showIPADuringQuiz: Bool = true
    @AppStorage("autoSpeakNewWord") private var autoSpeakNewWord: Bool = true
    @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled: Bool = true
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    @AppStorage("appAppearance") private var selectedAppearance: String = "system"

    @State private var showingEditNameAlert = false
    @State private var draftDisplayName: String = ""
    @State private var activeConfirmation: SettingsConfirmationRoute? = nil
    @State private var isDeletingAccount = false
    @State private var currentAvatarPath: String? = AvatarStorageService.shared.avatarPath(for: AccountSessionManager.shared.currentAccount.id)
    #if canImport(UIKit)
    @State private var avatarEditItem: AvatarEditItem? = nil
    #endif
    #if DEBUG
    @State private var activeSheet: SettingsSheetRoute? = CommandLine.arguments.contains("-open_auth") ? .account(nil) : nil
    #else
    @State private var activeSheet: SettingsSheetRoute? = nil
    #endif
    @State private var showingNotificationTimes = false
    @State private var actionFeedbackBanner: String? = nil
    @State private var isActionFeedbackError: Bool = false

    public init() {}

    private var activePreference: NotificationPreference? {
        preferences.first
    }

    private var resolvedDisplayName: String {
        let name = accountManager.currentAccount.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? userDisplayName : accountManager.currentAccount.displayName
    }

    private var appVersionFooterText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "Scrollingo · Phiên bản \(short) (\(build))"
    }

    public var body: some View {
        NavigationStack {
            scrollBodyContent
                .navigationTitle("Cài đặt")
                .navigationBarTitleDisplayMode(.large)
                .refreshable {
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                }
        }
        .modifier(
            SettingsLifecycleModifier(
                modelContext: modelContext,
                statsService: statsService,
                dailyWordGoal: dailyWordGoal,
                dailyNewWordsLimit: dailyNewWordsLimit,
                streakFreezeEnabled: streakFreezeEnabled,
                soundEffectsEnabled: soundEffectsEnabled,
                onSyncAccountState: syncStateFromAccount,
                onAutoOpenAvatarIfNeeded: autoOpenAvatarEditorIfRequested
            )
        )
        .modifier(
            SettingsPresentationsModifier(
                modelContext: modelContext,
                accountManager: accountManager,
                showingEditNameAlert: $showingEditNameAlert,
                draftDisplayName: $draftDisplayName,
                userDisplayName: $userDisplayName,
                activeConfirmation: $activeConfirmation,
                activeSheet: $activeSheet,
                isDeletingAccount: $isDeletingAccount,
                actionFeedbackBanner: $actionFeedbackBanner,
                isActionFeedbackError: $isActionFeedbackError
            )
        )
        #if canImport(UIKit)
        .modifier(
            SettingsAvatarEditorCoverModifier(
                avatarEditItem: $avatarEditItem,
                accountManager: accountManager,
                currentAvatarPath: $currentAvatarPath,
                actionFeedbackBanner: $actionFeedbackBanner,
                isActionFeedbackError: $isActionFeedbackError
            )
        )
        #endif
    }

    private var scrollBodyContent: some View {
        SettingsScrollContentView(
            snapshot: statsService.snapshot,
            profile: accountManager.currentAccount,
            resolvedDisplayName: resolvedDisplayName,
            currentAvatarPath: currentAvatarPath,
            isDeletingAccount: isDeletingAccount,
            appVersionFooterText: appVersionFooterText,
            activePreference: activePreference,
            modelContext: modelContext,
            actionFeedbackBanner: $actionFeedbackBanner,
            isActionFeedbackError: $isActionFeedbackError,
            newWordsPerSessionLimit: $newWordsPerSessionLimit,
            dailyWordGoal: $dailyWordGoal,
            dailyNewWordsLimit: $dailyNewWordsLimit,
            streakFreezeEnabled: $streakFreezeEnabled,
            preferredAccentRaw: $preferredAccentRaw,
            showIPADuringQuiz: $showIPADuringQuiz,
            autoSpeakNewWord: $autoSpeakNewWord,
            soundEffectsEnabled: $soundEffectsEnabled,
            hapticFeedbackEnabled: $hapticFeedbackEnabled,
            selectedAppearance: $selectedAppearance,
            showingNotificationTimes: $showingNotificationTimes,
            onTapEditName: {
                draftDisplayName = resolvedDisplayName
                showingEditNameAlert = true
            },
            onTapEditAvatar: {
                openAvatarEditorWithCurrentOrPreset(for: accountManager.currentAccount)
            },
            onAvatarPhotoDataPicked: { data in
                #if canImport(UIKit)
                if let image = UIImage(data: data) {
                    avatarEditItem = AvatarEditItem(image: image)
                }
                #endif
            },
            onTapRemoveAvatar: {
                let profile = accountManager.currentAccount
                if let path = currentAvatarPath, !path.isEmpty {
                    AvatarStorageService.shared.deleteAvatar(named: path, ownerId: profile.id)
                    currentAvatarPath = nil
                    isActionFeedbackError = false
                    actionFeedbackBanner = "Đã gỡ ảnh đại diện về mặc định."
                    NotificationCenter.default.post(name: .scrollingoAccountDidChange, object: profile.id)
                }
            },
            onOpenAccountSheet: { route in
                activeSheet = .account(route)
            },
            onRequestSignOut: {
                activeConfirmation = .signOut
            },
            onRequestDeleteAccount: {
                activeConfirmation = .deleteAccount
            },
            onStartGuidedTour: {
                tourController.startOverviewTour(
                    for: accountManager.currentAccount.id,
                    startingAt: .homeHeroOverview,
                    isReplay: true
                )
            },
            onReplayOnboarding: {
                onboardingStore.requestOnboardingReplay()
            },
            onOpenPrivacySummary: {
                activeSheet = .privacySummary
            },
            onRescheduleNotifications: rescheduleNotifications(for:)
        )
    }

    private func syncStateFromAccount(refreshGoalsAndFreeze: Bool) {
        let profile = accountManager.currentAccount
        userDisplayName = profile.displayName
        currentAvatarPath = AvatarStorageService.shared.avatarPath(for: profile.id)
        if refreshGoalsAndFreeze {
            dailyWordGoal = DailyGoalAndStreakService.currentDailyWordGoal()
            dailyNewWordsLimit = DailyGoalAndStreakService.currentDailyNewWordsLimit()
            streakFreezeEnabled = DailyGoalAndStreakService.isStreakFreezeEnabled()
            VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
        }
    }

    private func autoOpenAvatarEditorIfRequested() {
        #if DEBUG && canImport(UIKit)
        if CommandLine.arguments.contains("-open_avatar_editor"), avatarEditItem == nil {
            let initialImg = currentAvatarPath.flatMap {
                AvatarStorageService.shared.loadAvatar(named: $0, ownerId: accountManager.currentAccount.id)
            } ?? AvatarStorageService.renderPresetAvatarImage(.catCobalt, size: 512)
            avatarEditItem = AvatarEditItem(image: initialImg)
        }
        #endif
    }

    private func openAvatarEditorWithCurrentOrPreset(for profile: AccountProfile) {
        #if canImport(UIKit)
        if let path = currentAvatarPath,
           let loaded = AvatarStorageService.shared.loadAvatar(named: path, ownerId: profile.id) {
            avatarEditItem = AvatarEditItem(image: loaded)
        } else {
            let presetImg = AvatarStorageService.renderPresetAvatarImage(.catCobalt, size: 512)
            avatarEditItem = AvatarEditItem(image: presetImg)
        }
        #endif
    }

    private func rescheduleNotifications(for pref: NotificationPreference) {
        var descriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.nextReviewAt, order: .forward)]
        )
        descriptor.fetchLimit = 40
        let fetched = (try? modelContext.fetch(descriptor)) ?? []
        let filtered = fetched.filter { $0.isEligibleForActiveStudy && !QuizEngine.isConnectorOrDiscourseWord($0) }
        let sampleWords = filtered.isEmpty ? fetched : filtered
        let prefSnapshot = NotificationPreferenceSnapshot(from: pref)
        let wordSnapshots = sampleWords.map(NotificationWordSnapshot.init(from:))
        Task {
            if prefSnapshot.isEnabled {
                _ = await NotificationScheduler.shared.scheduleDailyNotifications(
                    preferenceSnapshot: prefSnapshot,
                    wordSnapshots: wordSnapshots
                )
            } else {
                NotificationScheduler.shared.cancelAllScheduledNotifications()
            }
        }
    }
}

// MARK: - Scroll Container View

private struct SettingsScrollContentView: View {
    let snapshot: VocabularyLibrarySnapshot
    let profile: AccountProfile
    let resolvedDisplayName: String
    let currentAvatarPath: String?
    let isDeletingAccount: Bool
    let appVersionFooterText: String
    let activePreference: NotificationPreference?
    let modelContext: ModelContext

    @Binding var actionFeedbackBanner: String?
    @Binding var isActionFeedbackError: Bool
    @Binding var newWordsPerSessionLimit: Int
    @Binding var dailyWordGoal: Int
    @Binding var dailyNewWordsLimit: Int
    @Binding var streakFreezeEnabled: Bool
    @Binding var preferredAccentRaw: String
    @Binding var showIPADuringQuiz: Bool
    @Binding var autoSpeakNewWord: Bool
    @Binding var soundEffectsEnabled: Bool
    @Binding var hapticFeedbackEnabled: Bool
    @Binding var selectedAppearance: String
    @Binding var showingNotificationTimes: Bool

    let onTapEditName: () -> Void
    let onTapEditAvatar: () -> Void
    let onAvatarPhotoDataPicked: @MainActor (Data) -> Void
    let onTapRemoveAvatar: () -> Void
    let onOpenAccountSheet: (AccountSignInSheet.AuthRoute?) -> Void
    let onRequestSignOut: () -> Void
    let onRequestDeleteAccount: () -> Void
    let onStartGuidedTour: () -> Void
    let onReplayOnboarding: () -> Void
    let onOpenPrivacySummary: () -> Void
    let onRescheduleNotifications: (NotificationPreference) -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                if let feedback = actionFeedbackBanner {
                    SettingsFeedbackBannerView(
                        feedback: feedback,
                        isError: isActionFeedbackError,
                        onDismiss: {
                            actionFeedbackBanner = nil
                            isActionFeedbackError = false
                        }
                    )
                }

                SettingsProfileSectionBlockView(
                    snapshot: snapshot,
                    profile: profile,
                    resolvedDisplayName: resolvedDisplayName,
                    currentAvatarPath: currentAvatarPath,
                    onTapEditName: onTapEditName,
                    onTapEditAvatar: onTapEditAvatar,
                    onAvatarPhotoDataPicked: onAvatarPhotoDataPicked,
                    onTapRemoveAvatar: onTapRemoveAvatar,
                    onOpenAccountSheet: { onOpenAccountSheet(nil) },
                    onRequestSignOut: onRequestSignOut
                )

                SettingsProgressBlockView(snapshot: snapshot)

                SettingsStudyPreferencesSectionView(
                    snapshot: snapshot,
                    newWordsPerSessionLimit: $newWordsPerSessionLimit,
                    dailyWordGoal: $dailyWordGoal,
                    dailyNewWordsLimit: $dailyNewWordsLimit,
                    streakFreezeEnabled: $streakFreezeEnabled,
                    preferredAccentRaw: $preferredAccentRaw,
                    showIPADuringQuiz: $showIPADuringQuiz,
                    autoSpeakNewWord: $autoSpeakNewWord
                )

                SettingsAppAndRemindersSectionView(
                    activePreference: activePreference,
                    modelContext: modelContext,
                    showingNotificationTimes: $showingNotificationTimes,
                    soundEffectsEnabled: $soundEffectsEnabled,
                    hapticFeedbackEnabled: $hapticFeedbackEnabled,
                    selectedAppearance: $selectedAppearance,
                    onReschedule: onRescheduleNotifications
                )

                if profile.provider != .guest {
                    SettingsAccountSecuritySectionView(
                        profile: profile,
                        isDeletingAccount: isDeletingAccount,
                        onClaimUsername: { email in
                            onOpenAccountSheet(.claimUsername(email))
                        },
                        onChangePassword: {
                            onOpenAccountSheet(.changePassword)
                        },
                        onRequestDeleteAccount: onRequestDeleteAccount
                    )
                }

                SettingsHelpAndInfoSectionView(
                    onStartGuidedTour: onStartGuidedTour,
                    onReplayOnboarding: onReplayOnboarding,
                    onOpenPrivacySummary: onOpenPrivacySummary
                )

                Text(appVersionFooterText)
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.mutedLavender)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
    }
}

// MARK: - Lifecycle & Presentation ViewModifiers

private struct SettingsLifecycleModifier: ViewModifier {
    let modelContext: ModelContext
    let statsService: VocabularyStatisticsService
    let dailyWordGoal: Int
    let dailyNewWordsLimit: Int
    let streakFreezeEnabled: Bool
    let soundEffectsEnabled: Bool
    let onSyncAccountState: (Bool) -> Void
    let onAutoOpenAvatarIfNeeded: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                onSyncAccountState(false)
                if !statsService.hasLoadedOnce {
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                }
                onAutoOpenAvatarIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollingoAccountDidChange)) { _ in
                onSyncAccountState(true)
            }
            .onChange(of: dailyWordGoal) { _, _ in
                VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            }
            .onChange(of: dailyNewWordsLimit) { _, _ in
                VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            }
            .onChange(of: streakFreezeEnabled) { _, _ in
                VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
            }
            .onChange(of: soundEffectsEnabled) { _, newValue in
                if newValue {
                    AudioService.shared.playSoundEffect(.correct)
                }
            }
    }
}

private struct SettingsPresentationsModifier: ViewModifier {
    let modelContext: ModelContext
    let accountManager: AccountSessionManager
    @Binding var showingEditNameAlert: Bool
    @Binding var draftDisplayName: String
    @Binding var userDisplayName: String
    @Binding var activeConfirmation: SettingsConfirmationRoute?
    @Binding var activeSheet: SettingsSheetRoute?
    @Binding var isDeletingAccount: Bool
    @Binding var actionFeedbackBanner: String?
    @Binding var isActionFeedbackError: Bool

    func body(content: Content) -> some View {
        content
            .alert("Đổi tên hiển thị", isPresented: $showingEditNameAlert) {
                TextField("Tên của bạn", text: $draftDisplayName)
                Button("Lưu") {
                    let trimmed = draftDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        userDisplayName = trimmed
                        accountManager.updateActiveDisplayName(trimmed)
                    }
                }
                Button("Hủy", role: .cancel) {}
            }
            .confirmationDialog(
                activeConfirmation?.title ?? "",
                isPresented: Binding(
                    get: { activeConfirmation != nil },
                    set: { if !$0 { activeConfirmation = nil } }
                ),
                titleVisibility: .visible,
                presenting: activeConfirmation
            ) { route in
                switch route {
                case .signOut:
                    Button("Đăng xuất", role: .destructive) {
                        accountManager.signOut(context: modelContext)
                        userDisplayName = accountManager.currentAccount.displayName
                        isActionFeedbackError = false
                        actionFeedbackBanner = "Đã đăng xuất về chế độ Khách. Bộ từ và tiến độ của tài khoản này vẫn được giữ nguyên."
                    }
                    Button("Hủy", role: .cancel) {}
                case .deleteAccount:
                    Button("Xóa vĩnh viễn tài khoản", role: .destructive) {
                        guard !isDeletingAccount else { return }
                        isDeletingAccount = true
                        Task {
                            let outcome = await accountManager.deleteActiveAccount(context: modelContext)
                            await MainActor.run {
                                isDeletingAccount = false
                                userDisplayName = accountManager.currentAccount.displayName
                                switch outcome {
                                case .success(let message):
                                    isActionFeedbackError = false
                                    actionFeedbackBanner = message
                                case .failure(let error):
                                    isActionFeedbackError = true
                                    actionFeedbackBanner = error.localizedDescription
                                }
                            }
                        }
                    }
                    Button("Hủy", role: .cancel) {}
                }
            } message: { route in
                Text(route.messageText)
            }
            .sheet(
                item: $activeSheet,
                onDismiss: {
                    VocabularyStatisticsService.shared.refreshIfNeeded(context: modelContext, force: true)
                }
            ) { route in
                SettingsSheetContentView(route: route)
            }
    }
}

private struct SettingsSheetContentView: View {
    let route: SettingsSheetRoute

    var body: some View {
        switch route {
        case .privacySummary:
            SettingsPrivacySummarySheetView()
        case .account(let initialRoute):
            AccountSignInSheet(initialRoute: initialRoute)
        }
    }
}

#if canImport(UIKit)
private struct SettingsAvatarEditorCoverModifier: ViewModifier {
    @Binding var avatarEditItem: AvatarEditItem?
    let accountManager: AccountSessionManager
    @Binding var currentAvatarPath: String?
    @Binding var actionFeedbackBanner: String?
    @Binding var isActionFeedbackError: Bool

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: $avatarEditItem) { item in
                AvatarEditorView(
                    image: item.image,
                    onCancel: {
                        avatarEditItem = nil
                    },
                    onDone: { edited in
                        let ownerId = accountManager.currentAccount.id
                        do {
                            let saved = try AvatarStorageService.shared.saveAvatar(
                                image: edited,
                                prefix: "profile",
                                ownerId: ownerId,
                                oldAvatarPath: currentAvatarPath
                            )
                            currentAvatarPath = saved
                            isActionFeedbackError = false
                            actionFeedbackBanner = "Đã lưu ảnh đại diện mới."
                            NotificationCenter.default.post(name: .scrollingoAccountDidChange, object: ownerId)
                        } catch {
                            isActionFeedbackError = true
                            actionFeedbackBanner = "Không thể lưu ảnh đại diện: \(error.localizedDescription)"
                        }
                        avatarEditItem = nil
                    }
                )
            }
    }
}
#endif

// MARK: - Section Subviews

private struct SettingsFeedbackBannerView: View {
    let feedback: String
    let isError: Bool
    let onDismiss: () -> Void

    var body: some View {
        let accentColor = isError ? Theme.Colors.softRedError : Theme.Colors.emeraldSuccess
        HStack(spacing: 8) {
            ScrollingoInlineIcon(
                isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill",
                size: 16,
                color: accentColor
            )
            Text(feedback)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            Spacer()
            Button(action: onDismiss) {
                ScrollingoInlineIcon("xmark", size: 12, color: Theme.Colors.mutedLavender)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accentColor.opacity(0.35), lineWidth: 1)
        )
    }
}

private struct SettingsProfileSectionBlockView: View {
    let snapshot: VocabularyLibrarySnapshot
    let profile: AccountProfile
    let resolvedDisplayName: String
    let currentAvatarPath: String?
    let onTapEditName: () -> Void
    let onTapEditAvatar: () -> Void
    let onAvatarPhotoDataPicked: @MainActor (Data) -> Void
    let onTapRemoveAvatar: () -> Void
    let onOpenAccountSheet: () -> Void
    let onRequestSignOut: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hồ sơ & Tài khoản")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.mutedLavender)
                .padding(.leading, 4)

            SettingsProfileHeaderCardView(
                snapshot: snapshot,
                profile: profile,
                resolvedDisplayName: resolvedDisplayName,
                currentAvatarPath: currentAvatarPath,
                onTapEditName: onTapEditName,
                onTapEditAvatar: onTapEditAvatar,
                onAvatarPhotoDataPicked: onAvatarPhotoDataPicked,
                onTapRemoveAvatar: onTapRemoveAvatar,
                onOpenAccountSheet: onOpenAccountSheet,
                onRequestSignOut: onRequestSignOut
            )
        }
    }
}

private struct SettingsProfileHeaderCardView: View {
    let snapshot: VocabularyLibrarySnapshot
    let profile: AccountProfile
    let resolvedDisplayName: String
    let currentAvatarPath: String?
    let onTapEditName: () -> Void
    let onTapEditAvatar: () -> Void
    let onAvatarPhotoDataPicked: @MainActor (Data) -> Void
    let onTapRemoveAvatar: () -> Void
    let onOpenAccountSheet: () -> Void
    let onRequestSignOut: () -> Void

    #if canImport(PhotosUI)
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    #endif

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                profileAvatarView

                VStack(alignment: .leading, spacing: 5) {
                    nameAndEditRow
                    providerIdentityRow
                    avatarActionStrip
                }
            }

            HStack(spacing: 8) {
                SettingsProfileStatPillView(
                    icon: "flame.fill",
                    iconColor: Theme.Colors.streakOrange,
                    value: "\(snapshot.currentStreakDays) ngày",
                    label: "Chuỗi học",
                    tint: Theme.Colors.streakOrangeTint
                )
                SettingsProfileStatPillView(
                    icon: "book.closed.fill",
                    iconColor: Theme.Colors.prepBlue,
                    value: "\(snapshot.learnedTotalCount)/\(snapshot.libraryWordsCount)",
                    label: "Từ đã học",
                    tint: Theme.Colors.prepBlueTint
                )
                SettingsProfileStatPillView(
                    icon: "folder.fill",
                    iconColor: Theme.Colors.memorySolid,
                    value: "\(snapshot.myLibraryCollectionsCount) bộ",
                    label: "Bộ từ",
                    tint: Theme.Colors.learningGreenTint
                )
            }

            accountEntryButtons
        }
        .padding(16)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
        )
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.Colors.tactileBorderBottom)
                .offset(y: 3)
        )
        .padding(.bottom, 3)
    }

    private var nameAndEditRow: some View {
        HStack(spacing: 8) {
            Text(resolvedDisplayName)
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onTapEditName) {
                ScrollingoInlineIcon("pencil", size: 12, color: Theme.Colors.prepBlue)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.prepBlueTint,
                    depthColor: Theme.Colors.prepBlue.opacity(0.26),
                    borderColor: Theme.Colors.prepBlue.opacity(0.20),
                    cornerRadius: 13,
                    depthHeight: 2
                )
            )
            .accessibilityLabel("Đổi tên hiển thị")

            Spacer(minLength: 4)
        }
    }

    @ViewBuilder
    private var providerIdentityRow: some View {
        if profile.provider == .guest {
            Text("Chế độ Khách")
                .font(AppTypography.settingsDescription)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
        } else {
            HStack(spacing: 6) {
                Text(profile.maskedIdentifier)
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(profileProviderShortLabel(profile.provider))
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Theme.Colors.prepBlueTint)
                    .clipShape(Capsule())
            }
        }
    }

    private var profileAvatarView: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollingoAvatarView(
                ownerId: profile.id,
                avatarPath: currentAvatarPath,
                displayName: resolvedDisplayName,
                isGuest: profile.provider == .guest,
                size: 64,
                showBorder: true,
                borderColor: profile.provider == .guest
                    ? Theme.Colors.streakOrange.opacity(0.45)
                    : Theme.Colors.prepBlue.opacity(0.35)
            )
            .onTapGesture(perform: onTapEditAvatar)

            #if canImport(PhotosUI)
            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                ZStack {
                    Circle()
                        .fill(Theme.Colors.prepBlue)
                        .frame(width: 24, height: 24)
                    ScrollingoInlineIcon("camera.fill", size: 12, color: .white, accentColor: Theme.Colors.champagneGold)
                }
                .overlay(
                    Circle()
                        .stroke(Theme.Colors.surface, lineWidth: 2)
                )
            }
            .buttonStyle(.plain)
            .offset(x: 2, y: 2)
            .accessibilityLabel("Chọn ảnh đại diện từ thư viện")
            .accessibilityIdentifier("settings_avatar_camera_picker")
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                        await MainActor.run {
                            onAvatarPhotoDataPicked(data)
                            selectedPhotoItem = nil
                        }
                    }
                }
            }
            #endif
        }
    }

    private var avatarActionStrip: some View {
        HStack(spacing: 10) {
            #if canImport(UIKit)
            Button(action: onTapEditAvatar) {
                HStack(spacing: 4) {
                    ScrollingoInlineIcon(
                        currentAvatarPath != nil ? "slider.horizontal.3" : "face.smiling.inverse",
                        size: 12,
                        color: Theme.Colors.prepBlue
                    )
                    Text(currentAvatarPath != nil ? "Chỉnh ảnh" : "Chọn Avatar")
                        .font(AppTypography.metadataLabel)
                }
                .foregroundStyle(Theme.Colors.prepBlue)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Theme.Colors.prepBlueTint)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings_edit_avatar_button")
            #endif

            if let path = currentAvatarPath, !path.isEmpty {
                Button("Gỡ ảnh", role: .destructive, action: onTapRemoveAvatar)
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.softRedError)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings_remove_avatar_button")
            }
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private var accountEntryButtons: some View {
        if profile.provider == .guest {
            Button(action: onOpenAccountSheet) {
                HStack(spacing: 8) {
                    ScrollingoInlineIcon("person.badge.plus", size: 15, color: .white, accentColor: Color(hex: 0xFFC800))
                    Text("Đăng nhập hoặc tạo tài khoản")
                        .font(AppTypography.secondaryButton)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.prepBlue,
                    depthColor: Theme.Colors.prepBlueDepth,
                    cornerRadius: 14,
                    depthHeight: 3
                )
            )
            .accessibilityIdentifier("settings_account_entry_button")
        } else {
            HStack(spacing: 10) {
                Button(action: onOpenAccountSheet) {
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon("arrow.triangle.2.circlepath", size: 13, color: Theme.Colors.prepBlue)
                        Text("Chuyển tài khoản")
                            .font(AppTypography.metadataLabel)
                    }
                    .foregroundStyle(Theme.Colors.prepBlue)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.prepBlueTint,
                        depthColor: Theme.Colors.prepBlue.opacity(0.26),
                        borderColor: Theme.Colors.prepBlue.opacity(0.24),
                        cornerRadius: 12,
                        depthHeight: 2.5
                    )
                )
                .accessibilityIdentifier("settings_account_entry_button")

                Button(action: onRequestSignOut) {
                    HStack(spacing: 5) {
                        ScrollingoInlineIcon("rectangle.portrait.and.arrow.right", size: 13, color: Theme.Colors.softRedError)
                        Text("Đăng xuất")
                            .font(AppTypography.metadataLabel)
                    }
                    .foregroundStyle(Theme.Colors.softRedError)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.coralRedTint,
                        depthColor: Theme.Colors.coralRed.opacity(0.26),
                        borderColor: Theme.Colors.coralRed.opacity(0.25),
                        cornerRadius: 12,
                        depthHeight: 2.5
                    )
                )
            }
        }
    }

    private func profileProviderShortLabel(_ provider: AuthProviderKind) -> String {
        switch provider {
        case .google: return "Google"
        case .apple: return "Apple"
        case .email: return "Tài khoản"
        case .guest: return "Khách"
        }
    }
}

private struct SettingsProfileStatPillView: View {
    let icon: String
    let iconColor: Color
    let value: String
    let label: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                if icon == "flame.fill" {
                    ScrollingoFlameIcon(isFrozen: false, size: 13)
                } else {
                    ScrollingoVectorGlyph(
                        systemName: icon,
                        size: 13,
                        primaryColor: iconColor,
                        accentColor: iconColor.opacity(0.72)
                    )
                }
                Text(value)
                    .font(AppTypography.metadataLabel.monospacedDigit())
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Text(label)
                .font(AppTypography.settingsDescription)
                .foregroundStyle(Theme.Colors.mutedLavender)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(tint)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct SettingsProgressBlockView: View {
    let snapshot: VocabularyLibrarySnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tiến độ của bạn")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.mutedLavender)
                .padding(.leading, 4)

            SettingsLearningOverviewCardView(snapshot: snapshot)
            SettingsLearningAnalyticsCardView(snapshot: snapshot)
            SettingsWeeklyActivityCardView(snapshot: snapshot)
        }
    }
}

private struct SettingsLearningOverviewCardView: View {
    let snapshot: VocabularyLibrarySnapshot

    private var learnedPercent: Int {
        guard snapshot.libraryWordsCount > 0 else { return 0 }
        return Int((Double(snapshot.learnedTotalCount) / Double(snapshot.libraryWordsCount) * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Tổng quan học tập")
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Spacer()
                Text("Cần ôn: \(snapshot.dueReviewCount)")
                    .font(AppTypography.metadataLabel.monospacedDigit())
                    .foregroundStyle(Theme.Colors.mutedLavender)
            }

            HStack(spacing: 20) {
                SettingsLearningDonutChartView(snapshot: snapshot, learnedPercent: learnedPercent)

                VStack(spacing: 8) {
                    SettingsOverviewLegendRowView(title: WordMemoryLevel.newWord.fullVietnameseTitle, count: snapshot.newCount, level: .newWord)
                    SettingsOverviewLegendRowView(title: WordMemoryLevel.familiar.fullVietnameseTitle, count: snapshot.familiarCount, level: .familiar)
                    SettingsOverviewLegendRowView(title: WordMemoryLevel.solid.fullVietnameseTitle, count: snapshot.solidCount, level: .solid)
                    SettingsOverviewLegendRowView(title: WordMemoryLevel.mastered.fullVietnameseTitle, count: snapshot.masteredCount, level: .mastered)
                }
            }
        }
        .padding(16)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
        )
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.Colors.tactileBorderBottom)
                .offset(y: 3)
        )
        .padding(.bottom, 3)
    }
}

private struct SettingsLearningDonutChartView: View {
    let snapshot: VocabularyLibrarySnapshot
    let learnedPercent: Int

    var body: some View {
        let total = max(1, snapshot.libraryWordsCount)
        let masteredFrac = Double(snapshot.masteredCount) / Double(total)
        let solidFrac = Double(snapshot.solidCount) / Double(total)
        let familiarFrac = Double(snapshot.familiarCount) / Double(total)

        ZStack {
            Circle()
                .stroke(Theme.Colors.adaptiveTrack, lineWidth: 14)

            if snapshot.libraryWordsCount > 0 {
                Circle()
                    .trim(from: 0, to: familiarFrac + solidFrac + masteredFrac)
                    .stroke(Theme.Colors.memoryFamiliar, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    .rotationEffect(.degrees(-90))

                Circle()
                    .trim(from: 0, to: solidFrac + masteredFrac)
                    .stroke(Theme.Colors.memorySolid, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    .rotationEffect(.degrees(-90))

                Circle()
                    .trim(from: 0, to: masteredFrac)
                    .stroke(Theme.Colors.memoryMastered, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 1) {
                Text("\(learnedPercent)%")
                    .font(AppTypography.custom(.montserratSemiBold, size: 22, relativeTo: .title2, monospacedDigits: true))
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Text("Đã học")
                    .font(AppTypography.prominentMetricDescription)
                    .foregroundStyle(Theme.Colors.mutedLavender)
            }
        }
        .frame(width: 104, height: 104)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Đã học \(learnedPercent) phần trăm, \(snapshot.learnedTotalCount) trên \(snapshot.libraryWordsCount) từ")
    }
}

private struct SettingsOverviewLegendRowView: View {
    let title: String
    let count: Int
    let level: WordMemoryLevel

    var body: some View {
        HStack(spacing: 9) {
            MemoryLevelBadgeView(level: level, size: 24)
            Text(title)
                .font(AppTypography.settingsLabel)
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
            Spacer()
            Text("\(count)")
                .font(AppTypography.metadataLabel.monospacedDigit())
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
        }
    }
}

private struct SettingsLearningAnalyticsCardView: View {
    let snapshot: VocabularyLibrarySnapshot

    private var report: LearningAnalyticsReport {
        snapshot.learningAnalytics
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Phân tích ghi nhớ")
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Spacer()
                Text("\(report.trulyRememberedCount) từ nhớ vững")
                    .font(AppTypography.metadataLabel.monospacedDigit())
                    .foregroundStyle(Theme.Colors.emeraldSuccess)
            }

            VStack(spacing: 8) {
                retentionRow(
                    title: "Tự nhớ đúng lần đầu",
                    value: LearningAnalyticsReport.formattedRate(report.firstTryActiveRecallRate),
                    isReady: report.firstTryActiveRecallRate != nil
                )
                retentionRow(
                    title: "Tỷ lệ nhớ sau 7 ngày",
                    value: LearningAnalyticsReport.formattedRate(report.retention7DayRate),
                    isReady: report.retention7DayRate != nil
                )
                retentionRow(
                    title: "Tỷ lệ nhớ sau 30 ngày",
                    value: LearningAnalyticsReport.formattedRate(report.retention30DayRate),
                    isReady: report.retention30DayRate != nil
                )
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Hồ sơ 5 kỹ năng")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(Theme.Colors.mutedLavender)

                ForEach(report.skillSummaries) { item in
                    skillSummaryRow(item)
                }

                if let strongest = report.strongestSkill, let weakest = report.weakestSkill, strongest != weakest {
                    Text("Mạnh nhất: \(strongest.displayTitle) · Cần luyện thêm: \(weakest.displayTitle)")
                        .font(AppTypography.custom(.notoSansMedium, size: 11.5, relativeTo: .caption2))
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .padding(.top, 2)
                }
            }

            Divider()

            HStack {
                HStack(spacing: 5) {
                    ScrollingoInlineIcon("clock.fill", size: 13, color: Theme.Colors.adaptiveSecondaryText)
                    Text("Thời gian học: \(report.formattedStudyDuration)")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption))
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                }
                Spacer()
                Text("\(report.completedSessionsCount) phiên")
                    .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption, monospacedDigits: true))
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            }
        }
        .padding(16)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
        )
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.Colors.tactileBorderBottom)
                .offset(y: 3)
        )
        .padding(.bottom, 3)
    }

    private func retentionRow(title: String, value: String, isReady: Bool) -> some View {
        HStack {
            Text(title)
                .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
                .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
            Spacer(minLength: 8)
            Text(value)
                .font(AppTypography.custom(.notoSansSemiBold, size: isReady ? 13.5 : 11.5, relativeTo: .footnote, monospacedDigits: true))
                .foregroundStyle(isReady ? Theme.Colors.adaptivePrimaryText : Theme.Colors.mutedLavender)
        }
    }

    private func skillSummaryRow(_ item: SkillAnalyticsSummary) -> some View {
        let tint: Color = {
            guard let score = item.averageScore, item.assessedWordsCount > 0 else {
                return Theme.Colors.mutedLavender
            }
            if score >= 80 { return Theme.Colors.emeraldSuccess }
            if score >= 55 { return Theme.Colors.amberWarning }
            return Theme.Colors.coralRed
        }()

        return HStack(spacing: 8) {
            ScrollingoInlineIcon(item.skill.iconName, size: 14, color: tint)
                .frame(width: 18)

            Text(item.skill.displayTitle)
                .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)

            Spacer(minLength: 6)

            if let score = item.averageScore, item.assessedWordsCount > 0 {
                ProgressView(value: Double(score), total: 100.0)
                    .tint(tint)
                    .frame(width: 68)
                Text("\(score)%")
                    .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption, monospacedDigits: true))
                    .foregroundStyle(tint)
                    .frame(width: 38, alignment: .trailing)
            } else {
                Text(SkillAssessmentStatus.unassessed.displayTitle)
                    .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2))
                    .foregroundStyle(Theme.Colors.mutedLavender)
            }
        }
    }
}

private struct SettingsWeeklyActivityCardView: View {
    let snapshot: VocabularyLibrarySnapshot

    private var weeklyMaxCount: Int {
        max(1, snapshot.weeklyActivity.map(\.wordsLearnedCount).max() ?? 0)
    }

    private var weeklyTotalLearned: Int {
        snapshot.weeklyActivity.reduce(0) { $0 + $1.wordsLearnedCount }
    }

    private var weeklyTotalReviews: Int {
        snapshot.weeklyActivity.reduce(0) { $0 + $1.reviewCount }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Hoạt động trong tuần")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Spacer()
                Text("\(weeklyTotalLearned) từ · \(weeklyTotalReviews) lượt ôn")
                    .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption, monospacedDigits: true))
                    .foregroundStyle(Theme.Colors.mutedLavender)
            }

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(snapshot.weeklyActivity) { day in
                    SettingsWeeklyBarColumnView(day: day, weeklyMaxCount: weeklyMaxCount)
                }
            }
            .frame(height: 118, alignment: .bottom)
        }
        .padding(16)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
        )
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.Colors.tactileBorderBottom)
                .offset(y: 3)
        )
        .padding(.bottom, 3)
    }
}

private struct SettingsWeeklyBarColumnView: View {
    let day: WeeklyDayActivity
    let weeklyMaxCount: Int

    var body: some View {
        let barHeight: CGFloat = day.wordsLearnedCount > 0
            ? max(12, CGFloat(day.wordsLearnedCount) / CGFloat(weeklyMaxCount) * 76)
            : 6

        VStack(spacing: 6) {
            Text("\(day.wordsLearnedCount)")
                .font(AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2, monospacedDigits: true))
                .foregroundStyle(day.wordsLearnedCount > 0 ? Theme.Colors.adaptivePrimaryText : Theme.Colors.mutedLavender)

            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(
                    day.wordsLearnedCount > 0
                        ? (day.isToday ? Theme.Colors.streakOrange : Theme.Colors.learningGreen)
                        : Theme.Colors.adaptiveTrack
                )
                .frame(height: barHeight)

            Text(day.weekdayLabel)
                .font(day.isToday ? AppTypography.custom(.notoSansSemiBold, size: 11, relativeTo: .caption2) : AppTypography.custom(.notoSansMedium, size: 11, relativeTo: .caption2))
                .foregroundStyle(day.isToday ? Theme.Colors.adaptivePrimaryText : Theme.Colors.mutedLavender)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(day.weekdayLabel): \(day.wordsLearnedCount) từ mới đạt Đã học, \(day.reviewCount) lượt ôn")
    }
}

// MARK: - Section 3: Học tập (Gọn 6 tùy chọn cốt lõi)

private struct SettingsStudyPreferencesSectionView: View {
    let snapshot: VocabularyLibrarySnapshot
    @Binding var newWordsPerSessionLimit: Int
    @Binding var dailyWordGoal: Int
    @Binding var dailyNewWordsLimit: Int
    @Binding var streakFreezeEnabled: Bool
    @Binding var preferredAccentRaw: String
    @Binding var showIPADuringQuiz: Bool
    @Binding var autoSpeakNewWord: Bool

    var body: some View {
        SettingsSectionContainer(title: "Học tập") {
            VStack(spacing: 0) {
                SettingsStudyCoreRowsView(
                    snapshot: snapshot,
                    preferredAccentRaw: $preferredAccentRaw,
                    dailyWordGoal: $dailyWordGoal,
                    dailyNewWordsLimit: $dailyNewWordsLimit,
                    newWordsPerSessionLimit: $newWordsPerSessionLimit
                )

                Divider().padding(.leading, 54)

                SettingsStudyAssistRowsView(
                    snapshot: snapshot,
                    streakFreezeEnabled: $streakFreezeEnabled,
                    autoSpeakNewWord: $autoSpeakNewWord,
                    showIPADuringQuiz: $showIPADuringQuiz
                )
            }
        }
    }
}

private struct SettingsStudyCoreRowsView: View {
    let snapshot: VocabularyLibrarySnapshot
    @Binding var preferredAccentRaw: String
    @Binding var dailyWordGoal: Int
    @Binding var dailyNewWordsLimit: Int
    @Binding var newWordsPerSessionLimit: Int

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "waveform", color: Theme.Colors.prepBlue)
                Text("Giọng phát âm")
                    .font(AppTypography.settingsLabel)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Spacer()
                Picker("Giọng phát âm", selection: $preferredAccentRaw) {
                    Text("Mỹ (US)").tag(PronunciationAccent.us.rawValue)
                    Text("Anh (UK)").tag(PronunciationAccent.uk.rawValue)
                }
                .pickerStyle(.segmented)
                .frame(width: 158)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            Divider().padding(.leading, 54)

            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "flame.circle.fill", color: Theme.Colors.streakOrange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mục tiêu mỗi ngày")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Text("Hôm nay: \(snapshot.todayGoalCompletedCount)/\(dailyWordGoal) từ")
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.mutedLavender)
                }
                Spacer()
                Picker("Mục tiêu mỗi ngày", selection: $dailyWordGoal) {
                    ForEach(DailyGoalAndStreakService.supportedDailyGoals, id: \.self) { goal in
                        Text("\(goal) từ").tag(goal)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.Colors.adaptivePrimaryText)
                .accessibilityIdentifier("settings_daily_goal_picker")
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            Divider().padding(.leading, 54)

            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "calendar.badge.plus", color: Theme.Colors.learningGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Số từ mới mỗi ngày")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Text(
                        dailyNewWordsLimit == 0
                            ? "Không giới hạn"
                            : "Hôm nay: \(snapshot.todayNewWordsLearnedCount)/\(dailyNewWordsLimit) từ"
                    )
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.mutedLavender)
                }
                Spacer()
                Picker("Số từ mới mỗi ngày", selection: $dailyNewWordsLimit) {
                    ForEach(DailyGoalAndStreakService.supportedDailyNewWordsLimits, id: \.self) { limit in
                        Text(limit == 0 ? "Không giới hạn" : "\(limit) từ").tag(limit)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.Colors.adaptivePrimaryText)
                .accessibilityIdentifier("settings_daily_new_words_limit_picker")
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            Divider().padding(.leading, 54)

            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "target", color: Theme.Colors.champagneGold)
                Text("Số từ mới mỗi buổi học")
                    .font(AppTypography.settingsLabel)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Spacer()
                Picker("Số từ mới mỗi lượt", selection: $newWordsPerSessionLimit) {
                    ForEach([3, 4, 5], id: \.self) { count in
                        Text("\(count) từ").tag(count)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.Colors.adaptivePrimaryText)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
        }
    }
}

private struct SettingsStudyAssistRowsView: View {
    let snapshot: VocabularyLibrarySnapshot
    @Binding var streakFreezeEnabled: Bool
    @Binding var autoSpeakNewWord: Bool
    @Binding var showIPADuringQuiz: Bool

    var body: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $streakFreezeEnabled) {
                HStack(spacing: 12) {
                    SettingsRowIconView(systemName: "snowflake", color: Theme.Colors.prepBlue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bảo vệ chuỗi ngày học")
                            .font(AppTypography.settingsLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Text("Còn \(snapshot.streakFreezeTokensRemaining)/2 lá chắn")
                            .font(AppTypography.settingsDescription)
                            .foregroundStyle(Theme.Colors.mutedLavender)
                    }
                }
            }
            .tint(Theme.Colors.prepBlue)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .accessibilityIdentifier("settings_streak_freeze_toggle")

            Divider().padding(.leading, 54)

            Toggle(isOn: $autoSpeakNewWord) {
                HStack(spacing: 12) {
                    SettingsRowIconView(systemName: "speaker.wave.2.fill", color: Theme.Colors.emeraldSuccess)
                    Text("Tự động phát âm từ mới")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
            }
            .tint(Theme.Colors.emeraldSuccess)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            Divider().padding(.leading, 54)

            Toggle(isOn: $showIPADuringQuiz) {
                HStack(spacing: 12) {
                    SettingsRowIconView(systemName: "textformat.abc", color: Theme.Colors.memorySolid)
                    Text("Hiển thị phiên âm IPA")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
            }
            .tint(Theme.Colors.emeraldSuccess)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
        }
    }
}

// MARK: - Section 4: Ứng dụng & Nhắc học

private struct SettingsAppAndRemindersSectionView: View {
    let activePreference: NotificationPreference?
    let modelContext: ModelContext
    @Binding var showingNotificationTimes: Bool
    @Binding var soundEffectsEnabled: Bool
    @Binding var hapticFeedbackEnabled: Bool
    @Binding var selectedAppearance: String
    let onReschedule: (NotificationPreference) -> Void

    var body: some View {
        SettingsSectionContainer(title: "Ứng dụng & Nhắc học") {
            VStack(spacing: 0) {
                SettingsStudyReminderRowsView(
                    activePreference: activePreference,
                    modelContext: modelContext,
                    showingNotificationTimes: $showingNotificationTimes,
                    onReschedule: onReschedule
                )

                Divider().padding(.leading, 54)

                SettingsAppBehaviorRowsView(
                    soundEffectsEnabled: $soundEffectsEnabled,
                    hapticFeedbackEnabled: $hapticFeedbackEnabled,
                    selectedAppearance: $selectedAppearance
                )
            }
        }
    }
}

private struct SettingsAppBehaviorRowsView: View {
    @Binding var soundEffectsEnabled: Bool
    @Binding var hapticFeedbackEnabled: Bool
    @Binding var selectedAppearance: String

    var body: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $soundEffectsEnabled) {
                HStack(spacing: 12) {
                    SettingsRowIconView(systemName: "music.note", color: Theme.Colors.champagneGold)
                    Text("Âm thanh hiệu ứng")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
            }
            .tint(Theme.Colors.emeraldSuccess)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            Divider().padding(.leading, 54)

            Toggle(isOn: $hapticFeedbackEnabled) {
                HStack(spacing: 12) {
                    SettingsRowIconView(systemName: "iphone.radiowaves.left.and.right", color: Theme.Colors.amberWarning)
                    Text("Rung phản hồi")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
            }
            .tint(Theme.Colors.emeraldSuccess)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            Divider().padding(.leading, 54)

            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "circle.lefthalf.filled", color: Theme.Colors.royalViolet)
                Text("Giao diện")
                    .font(AppTypography.settingsLabel)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Spacer()
                Picker("Giao diện", selection: $selectedAppearance) {
                    Text("Hệ thống").tag("system")
                    Text("Sáng").tag("light")
                    Text("Tối").tag("dark")
                }
                .pickerStyle(.menu)
                .tint(Theme.Colors.adaptivePrimaryText)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
        }
    }
}

private struct SettingsStudyReminderRowsView: View {
    let activePreference: NotificationPreference?
    let modelContext: ModelContext
    @Binding var showingNotificationTimes: Bool
    let onReschedule: (NotificationPreference) -> Void

    var body: some View {
        if let pref = activePreference {
            Toggle(isOn: Binding(
                get: { pref.isEnabled },
                set: { newVal in
                    pref.isEnabled = newVal
                    try? modelContext.save()
                    onReschedule(pref)
                }
            )) {
                HStack(spacing: 12) {
                    SettingsRowIconView(systemName: "bell.badge.fill", color: Theme.Colors.amberWarning)
                    Text("Nhắc học mỗi ngày")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                }
            }
            .tint(Theme.Colors.emeraldSuccess)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)

            if pref.isEnabled {
                Divider().padding(.leading, 54)

                SettingsNotificationScheduleDisclosureView(
                    pref: pref,
                    modelContext: modelContext,
                    showingNotificationTimes: $showingNotificationTimes,
                    onReschedule: onReschedule
                )
            }
        } else {
            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "bell.badge.fill", color: Theme.Colors.amberWarning)
                Text("Chưa có lịch nhắc học")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                Spacer()
                Button("Tạo lịch nhắc") {
                    let created = NotificationPreference()
                    modelContext.insert(created)
                    try? modelContext.save()
                    onReschedule(created)
                }
                .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Theme.Colors.prepBlue)
                .clipShape(Capsule())
                .buttonStyle(.borderless)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
        }
    }
}

private struct SettingsNotificationScheduleDisclosureView: View {
    let pref: NotificationPreference
    let modelContext: ModelContext
    @Binding var showingNotificationTimes: Bool
    let onReschedule: (NotificationPreference) -> Void
    @State private var previewStatusMessage: String?

    var body: some View {
        DisclosureGroup(isExpanded: $showingNotificationTimes) {
            VStack(spacing: 10) {
                SettingsNotificationTimeRowView(
                    label: "Buổi sáng",
                    isOn: Binding(
                        get: { pref.morningEnabled },
                        set: {
                            pref.morningEnabled = $0
                            try? modelContext.save()
                            onReschedule(pref)
                        }
                    ),
                    hour: pref.morningTimeHour,
                    minute: pref.morningTimeMinute,
                    onUpdateTime: { newHour, newMinute in
                        pref.morningTimeHour = newHour
                        pref.morningTimeMinute = newMinute
                        try? modelContext.save()
                        onReschedule(pref)
                    }
                )

                SettingsNotificationTimeRowView(
                    label: "Buổi trưa",
                    isOn: Binding(
                        get: { pref.middayEnabled },
                        set: {
                            pref.middayEnabled = $0
                            try? modelContext.save()
                            onReschedule(pref)
                        }
                    ),
                    hour: pref.middayTimeHour,
                    minute: pref.middayTimeMinute,
                    onUpdateTime: { newHour, newMinute in
                        pref.middayTimeHour = newHour
                        pref.middayTimeMinute = newMinute
                        try? modelContext.save()
                        onReschedule(pref)
                    }
                )

                SettingsNotificationTimeRowView(
                    label: "Buổi tối",
                    isOn: Binding(
                        get: { pref.nightEnabled },
                        set: {
                            pref.nightEnabled = $0
                            try? modelContext.save()
                            onReschedule(pref)
                        }
                    ),
                    hour: pref.nightTimeHour,
                    minute: pref.nightTimeMinute,
                    onUpdateTime: { newHour, newMinute in
                        pref.nightTimeHour = newHour
                        pref.nightTimeMinute = newMinute
                        try? modelContext.save()
                        onReschedule(pref)
                    }
                )

                HStack {
                    Text("Số từ mỗi thông báo")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    Spacer()
                    Picker("", selection: Binding(
                        get: { pref.wordsPerNotification },
                        set: {
                            pref.wordsPerNotification = $0
                            try? modelContext.save()
                            onReschedule(pref)
                        }
                    )) {
                        Text("1 từ").tag(1)
                        Text("2 từ").tag(2)
                        Text("3 từ").tag(3)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 168)
                }

                Button {
                    AudioService.shared.playSoundEffect(.uiTap)
                    sendPreviewNotification()
                } label: {
                    HStack(spacing: 8) {
                        ScrollingoInlineIcon("paperplane.fill", size: 14, color: Theme.Colors.royalViolet)
                        Text("Gửi thử thông báo ngay")
                            .font(Theme.Typography.caption.weight(.semibold))
                        Spacer()
                        if let previewStatusMessage {
                            Text(previewStatusMessage)
                                .font(AppTypography.custom(.notoSansSemiBold, size: 12, relativeTo: .caption2))
                                .foregroundStyle(Theme.Colors.emeraldSuccess)
                        }
                    }
                    .foregroundStyle(Theme.Colors.royalViolet)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Theme.Colors.royalViolet.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 8)
        } label: {
            HStack(spacing: 12) {
                SettingsRowIconView(systemName: "clock.fill", color: Theme.Colors.royalViolet)
                Text("Giờ nhắc học (\(String(format: "%02d:%02d", pref.morningTimeHour, pref.morningTimeMinute)) · \(String(format: "%02d:%02d", pref.middayTimeHour, pref.middayTimeMinute)) · \(String(format: "%02d:%02d", pref.nightTimeHour, pref.nightTimeMinute)))")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
    }

    private func sendPreviewNotification() {
        var descriptor = FetchDescriptor<VocabularyWord>(
            sortBy: [SortDescriptor(\.nextReviewAt, order: .forward)]
        )
        descriptor.fetchLimit = 40
        let fetched = (try? modelContext.fetch(descriptor)) ?? []
        let eligible = fetched.filter { $0.isEligibleForActiveStudy && !QuizEngine.isConnectorOrDiscourseWord($0) }
        let pool = eligible.isEmpty ? fetched : eligible
        let requestedCount = min(3, max(1, pref.wordsPerNotification))
        let chosenWords = Array(pool.prefix(requestedCount))
        let wordSnapshots: [NotificationWordSnapshot]
        if chosenWords.isEmpty {
            wordSnapshots = [
                NotificationWordSnapshot(
                    word: "Travel",
                    ipa: "/ˈtræv.əl/",
                    vietnameseMeaning: "Du lịch",
                    exampleSentence: "They love to travel and explore new cultures."
                )
            ]
        } else {
            wordSnapshots = chosenWords.map(NotificationWordSnapshot.init(from:))
        }
        let soundEnabled = pref.soundEnabled
        previewStatusMessage = "Đang gửi..."
        Task {
            let sent = await NotificationScheduler.shared.sendPreviewStudyNotification(
                wordSnapshots: wordSnapshots,
                soundEnabled: soundEnabled
            )
            await MainActor.run {
                previewStatusMessage = sent ? "Đã gửi (~1.5s)" : "Chưa bật quyền"
            }
        }
    }
}

private struct SettingsNotificationTimeRowView: View {
    let label: String
    @Binding var isOn: Bool
    let hour: Int
    let minute: Int
    let onUpdateTime: (Int, Int) -> Void

    var body: some View {
        let dateBinding = Binding<Date>(
            get: {
                Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                let newHour = comps.hour ?? hour
                let newMinute = comps.minute ?? minute
                guard newHour != hour || newMinute != minute else { return }
                onUpdateTime(newHour, newMinute)
            }
        )

        HStack {
            Toggle(label, isOn: $isOn)
                .font(Theme.Typography.caption)
                .tint(Theme.Colors.emeraldSuccess)
            if isOn {
                DatePicker("", selection: dateBinding, displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
        }
    }
}

// MARK: - Section 5: Tài khoản (Chỉ hiển thị khi đã đăng nhập)

private struct SettingsAccountSecuritySectionView: View {
    let profile: AccountProfile
    let isDeletingAccount: Bool
    let onClaimUsername: (String) -> Void
    let onChangePassword: () -> Void
    let onRequestDeleteAccount: () -> Void

    var body: some View {
        SettingsSectionContainer(title: "Tài khoản") {
            VStack(spacing: 0) {
                if profile.provider == .email && (profile.username ?? "").isEmpty {
                    Button {
                        onClaimUsername(profile.email ?? "")
                    } label: {
                        HStack(spacing: 12) {
                            SettingsRowIconView(systemName: "at.badge.plus", color: Theme.Colors.prepBlue)
                            Text("Thiết lập tên người dùng (@username)")
                                .font(Theme.Typography.body)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            Spacer()
                            ScrollingoInlineIcon("chevron.right", size: 12, color: Theme.Colors.mutedLavender)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 54)
                }

                if profile.provider == .email {
                    Button(action: onChangePassword) {
                        HStack(spacing: 12) {
                            SettingsRowIconView(systemName: "lock.rotation", color: Theme.Colors.prepBlue)
                            Text("Đổi mật khẩu")
                                .font(Theme.Typography.body)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            Spacer()
                            ScrollingoInlineIcon("chevron.right", size: 12, color: Theme.Colors.mutedLavender)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 54)
                }

                Button(role: .destructive, action: onRequestDeleteAccount) {
                    HStack(spacing: 12) {
                        SettingsRowIconView(systemName: "trash.fill", color: Theme.Colors.softRedError)
                        Text(isDeletingAccount ? "Đang xóa tài khoản..." : "Xóa tài khoản vĩnh viễn")
                            .font(Theme.Typography.body)
                            .foregroundStyle(Theme.Colors.softRedError)
                        Spacer()
                        ScrollingoInlineIcon("chevron.right", size: 12, color: Theme.Colors.softRedError.opacity(0.65))
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isDeletingAccount)
                .accessibilityIdentifier("settings_delete_account_button")
            }
        }
    }
}

// MARK: - Section 6: Trợ giúp & Thông tin

private struct SettingsHelpAndInfoSectionView: View {
    let onStartGuidedTour: () -> Void
    let onReplayOnboarding: () -> Void
    let onOpenPrivacySummary: () -> Void

    var body: some View {
        SettingsSectionContainer(title: "Trợ giúp & Thông tin") {
            VStack(spacing: 0) {
                Button(action: onStartGuidedTour) {
                    HStack(spacing: 12) {
                        SettingsRowIconView(
                            systemName: "point.topleft.down.curvedto.point.bottomright.up",
                            color: Theme.Colors.prepBlue
                        )
                        Text("Hướng dẫn sử dụng")
                            .font(AppTypography.settingsLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Spacer()
                        ScrollingoInlineIcon("chevron.right", size: 12, color: Theme.Colors.mutedLavender)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_start_guided_tour_button")

                Divider().padding(.leading, 54)

                Button(action: onReplayOnboarding) {
                    HStack(spacing: 12) {
                        SettingsRowIconView(
                            systemName: "sparkles.rectangle.stack.fill",
                            color: Theme.Colors.streakOrange
                        )
                        Text("Xem lại giới thiệu")
                            .font(AppTypography.settingsLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Spacer()
                        ScrollingoInlineIcon("chevron.right", size: 12, color: Theme.Colors.mutedLavender)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_replay_onboarding_button")

                Divider().padding(.leading, 54)

                Button(action: onOpenPrivacySummary) {
                    HStack(spacing: 12) {
                        SettingsRowIconView(systemName: "hand.raised.fill", color: Theme.Colors.learningGreen)
                        Text("Quyền riêng tư")
                            .font(AppTypography.settingsLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Spacer()
                        ScrollingoInlineIcon("chevron.right", size: 12, color: Theme.Colors.mutedLavender)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_privacy_summary_button")
            }
        }
        .guidedTourTarget(.settingsReplayGuide)
    }
}

private struct SettingsPrivacySummarySheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    SettingsPrivacyInfoRowView(
                        icon: "person.badge.shield.checkmark.fill",
                        color: Theme.Colors.prepBlue,
                        title: "Tài khoản & Danh tính",
                        detail: "Email, tên hiển thị và mã người dùng chỉ dùng cho việc đăng nhập, tách riêng dữ liệu học giữa các tài khoản trên thiết bị. Bạn có thể xóa vĩnh viễn tài khoản bất cứ lúc nào."
                    )
                    SettingsPrivacyInfoRowView(
                        icon: "hourglass.badge.plus",
                        color: Theme.Colors.streakOrange,
                        title: "Dữ liệu Screen Time ở lại trên iPhone",
                        detail: "Scrollingo sử dụng quyền Screen Time của Apple. Danh sách ứng dụng bạn chọn chỉ lưu dưới dạng mã ẩn danh trên thiết bị và không gửi ra ngoài."
                    )
                    SettingsPrivacyInfoRowView(
                        icon: "hand.thumbsup.fill",
                        color: Theme.Colors.learningGreen,
                        title: "Không theo dõi quảng cáo",
                        detail: "Scrollingo không tích hợp quảng cáo và không theo dõi hoạt động của bạn qua các ứng dụng hoặc trang web khác."
                    )
                    SettingsPrivacyInfoRowView(
                        icon: "mic.fill",
                        color: Theme.Colors.royalViolet,
                        title: "Micro & Phát âm",
                        detail: "Quyền Micro và Nhận dạng giọng nói chỉ kích hoạt khi bạn chủ động bấm luyện nói trong bài học từ vựng."
                    )
                }
                .padding(Theme.Spacing.medium)
            }
            .background(Theme.Colors.background.ignoresSafeArea())
            .navigationTitle("Quyền riêng tư & Dữ liệu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }
}

private struct SettingsPrivacyInfoRowView: View {
    let icon: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            SettingsRowIconView(systemName: icon, color: color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(AppTypography.primaryMeaning)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Text(detail)
                    .font(AppTypography.settingsDescription)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .lineSpacing(AppTypography.readingLineSpacing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.2)
        )
    }
}

// MARK: - Shared Section & Icon Containers

private struct SettingsSectionContainer<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.mutedLavender)
                .padding(.leading, 4)

            content()
                .background(Theme.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
                )
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.Colors.tactileBorderBottom)
                        .offset(y: 3)
                )
                .padding(.bottom, 3)
        }
    }
}

private struct SettingsRowIconView: View {
    let systemName: String
    let color: Color

    var body: some View {
        let resolvedColor = (color == Theme.Colors.champagneGold) ? Theme.Colors.streakOrange : color
        TactileIconBadge(
            systemName: systemName,
            color: resolvedColor,
            depthColor: TactileIconBadge.depth(for: resolvedColor),
            size: 32,
            iconScale: 0.46,
            cornerRadiusRatio: 0.30,
            depthHeight: 2.5
        )
    }
}
