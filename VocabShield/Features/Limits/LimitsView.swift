import SwiftUI
import SwiftData
import UserNotifications
#if canImport(FamilyControls)
import FamilyControls
import ManagedSettings
#endif

public struct LimitsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \AppLimitRule.createdAt) private var rules: [AppLimitRule]

    @ObservedObject private var screenTimeManager = ScreenTimeManager.shared
    @ObservedObject private var coordinator = ScreenTimeMonitoringCoordinator.shared
    @ObservedObject private var emergencyManager = EmergencyExitManager.shared
    @ObservedObject private var unlockSessionManager = UnlockSessionManager.shared

    @State private var isPreWarningEnabled: Bool = SharedScreenTimeStore.shared.isPreWarningEnabled
    @State private var preWarningLeadSeconds: Int = SharedScreenTimeStore.shared.preWarningLeadSeconds
    @State private var shieldQuizQuestionCount: Int = SharedScreenTimeStore.shared.shieldQuizQuestionCount

    @State private var ruleToEdit: AppLimitRule?
    @State private var ruleToRebind: AppLimitRule?
    @State private var ruleToDelete: AppLimitRule?
    @State private var hasPerformedInitialSync: Bool = false
    @State private var showingEmergencyAlert: Bool = false
    @State private var showingFamilyPicker: Bool = false
    @State private var showingAuthRequiredAlert: Bool = false

    #if canImport(FamilyControls)
    @State private var activitySelection = FamilyActivitySelection()
    #endif

    public init() {}

    private var areAnyEnabled: Bool {
        rules.contains { $0.isEnabled }
    }

    private var enabledRulesCount: Int {
        rules.filter { $0.isEnabled && !$0.applicationTokenData.isEmpty }.count
    }

    public var body: some View {
        NavigationStack {
            LimitsScrollContentView(
                rules: rules,
                areAnyEnabled: areAnyEnabled,
                enabledRulesCount: enabledRulesCount,
                isAuthorized: screenTimeManager.isAuthorized(),
                emergencyRemainingCount: emergencyManager.remainingCountToday,
                coordinator: coordinator,
                modelContext: modelContext,
                isPreWarningEnabled: $isPreWarningEnabled,
                preWarningLeadSeconds: $preWarningLeadSeconds,
                shieldQuizQuestionCount: $shieldQuizQuestionCount,
                onTapAddRule: {
                    ruleToRebind = nil
                    requestAuthorizationAndOpenPicker()
                },
                onTapRequestAuthorization: {
                    Task {
                        _ = try? await screenTimeManager.requestAuthorization()
                        _ = screenTimeManager.reconcile(rules: rules)
                    }
                },
                onRebindRule: { rule in
                    ruleToRebind = rule
                    requestAuthorizationAndOpenPicker()
                },
                onEditRule: { rule in
                    ruleToEdit = rule
                },
                onRequestDeleteRule: { rule in
                    ruleToDelete = rule
                },
                onChangeShieldQuizQuestionCount: { newCount in
                    let store = SharedScreenTimeStore.shared
                    store.shieldQuizQuestionCount = newCount
                    store.updatePendingChallengesQuestionCount(newCount)
                    coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: false)
                },
                onTogglePreWarning: { newValue in
                    SharedScreenTimeStore.shared.isPreWarningEnabled = newValue
                    if newValue {
                        Task {
                            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                        }
                    }
                    _ = screenTimeManager.reconcile(rules: rules)
                    _ = coordinator.saveAndSync(context: modelContext, reason: .ruleEdited)
                },
                onChangePreWarningLeadSeconds: { newSeconds in
                    SharedScreenTimeStore.shared.preWarningLeadSeconds = newSeconds
                    _ = screenTimeManager.reconcile(rules: rules)
                    _ = coordinator.saveAndSync(context: modelContext, reason: .ruleEdited)
                },
                onToggleAllProtection: { newValue in
                    for rule in rules where !rule.applicationTokenData.isEmpty {
                        rule.isEnabled = newValue
                        rule.desiredStateRaw = newValue ? "monitoring" : "paused"
                        rule.appliedStateRaw = newValue ? "active" : "paused"
                    }
                    _ = coordinator.saveAndSync(context: modelContext, reason: .ruleToggled)
                },
                onRequestEmergency: {
                    showingEmergencyAlert = true
                }
            )
            .navigationTitle("Giới hạn")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        ruleToRebind = nil
                        requestAuthorizationAndOpenPicker()
                    } label: {
                        HStack(spacing: 4) {
                            ScrollingoInlineIcon("plus", size: 13, color: .white)
                            Text("Thêm")
                                .font(AppTypography.metadataLabel)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(Theme.Colors.prepBlue)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("limits_add_button")
                }
            }
            #if canImport(FamilyControls)
            .familyActivityPicker(isPresented: $showingFamilyPicker, selection: $activitySelection)
            .onChange(of: showingFamilyPicker) { _, isPresented in
                if !isPresented {
                    handleFamilyActivitySelection(activitySelection)
                }
            }
            #endif
            .modifier(
                LimitsPresentationsModifier(
                    rules: rules,
                    modelContext: modelContext,
                    screenTimeManager: screenTimeManager,
                    coordinator: coordinator,
                    emergencyManager: emergencyManager,
                    ruleToEdit: $ruleToEdit,
                    ruleToDelete: $ruleToDelete,
                    showingEmergencyAlert: $showingEmergencyAlert,
                    showingAuthRequiredAlert: $showingAuthRequiredAlert,
                    onEditSheetDismissed: {
                        shieldQuizQuestionCount = SharedScreenTimeStore.shared.shieldQuizQuestionCount
                        isPreWarningEnabled = SharedScreenTimeStore.shared.isPreWarningEnabled
                        preWarningLeadSeconds = SharedScreenTimeStore.shared.preWarningLeadSeconds
                    },
                    onDeleteRule: deleteRule(_:)
                )
            )
            .onAppear {
                isPreWarningEnabled = SharedScreenTimeStore.shared.isPreWarningEnabled
                preWarningLeadSeconds = SharedScreenTimeStore.shared.preWarningLeadSeconds
                shieldQuizQuestionCount = SharedScreenTimeStore.shared.shieldQuizQuestionCount
                guard !hasPerformedInitialSync else { return }
                hasPerformedInitialSync = true

                let migratedCount = AppLimitRule.migrateLegacySessionResetRulesIfNeeded(context: modelContext)
                screenTimeManager.checkCurrentStatus()
                _ = unlockSessionManager.checkSessionValidity()
                coordinator.refreshRegistrationStatus()
                coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: false)
                if migratedCount > 0 {
                    _ = coordinator.saveAndSync(context: modelContext, reason: .ruleEdited)
                }
            }
        }
    }

    private func deleteRule(_ rule: AppLimitRule) {
        modelContext.delete(rule)
        _ = coordinator.saveAndSync(context: modelContext, reason: .ruleDeleted)
        let remaining = (try? modelContext.fetch(FetchDescriptor<AppLimitRule>())) ?? []
        _ = screenTimeManager.reconcile(rules: remaining)
    }

    private func requestAuthorizationAndOpenPicker() {
        #if canImport(FamilyControls)
        if screenTimeManager.isAuthorized() {
            activitySelection = FamilyActivitySelection()
            showingFamilyPicker = true
        } else {
            Task {
                do {
                    let granted = try await screenTimeManager.requestAuthorization()
                    await MainActor.run {
                        if granted {
                            activitySelection = FamilyActivitySelection()
                            showingFamilyPicker = true
                        } else {
                            showingAuthRequiredAlert = true
                        }
                    }
                } catch {
                    await MainActor.run {
                        showingAuthRequiredAlert = true
                    }
                }
            }
        }
        #else
        showingAuthRequiredAlert = true
        #endif
    }

    #if canImport(FamilyControls)
    private func handleFamilyActivitySelection(_ selection: FamilyActivitySelection) {
        guard !selection.applicationTokens.isEmpty else { return }

        if let rebindRule = ruleToRebind, let token = selection.applicationTokens.first {
            guard let tokenData = try? PropertyListEncoder().encode(token), !tokenData.isEmpty else { return }
            rebindRule.applicationTokenData = tokenData
            if let resolvedName = Application(token: token).localizedDisplayName, !resolvedName.isEmpty {
                rebindRule.appDisplayName = resolvedName
            }
            if !MonitoringConfiguration.isValidThreshold(rebindRule.limitDurationSeconds) {
                rebindRule.limitDurationSeconds = 300
            }
            rebindRule.isEnabled = true
            rebindRule.desiredStateRaw = "monitoring"
            rebindRule.appliedStateRaw = "active"
            rebindRule.lastModifiedAt = Date()
            ruleToRebind = nil
            _ = screenTimeManager.reconcile(rules: rules)
            _ = coordinator.saveAndSync(context: modelContext, reason: .ruleRebound)
            return
        }

        var newlyCreatedRule: AppLimitRule?
        for token in selection.applicationTokens {
            guard let tokenData = try? PropertyListEncoder().encode(token), !tokenData.isEmpty else { continue }
            let resolvedName = Application(token: token).localizedDisplayName ?? "Ứng dụng đã chọn"
            if let existing = rules.first(where: { $0.applicationTokenData == tokenData }) {
                existing.appDisplayName = resolvedName
                existing.isEnabled = true
                existing.desiredStateRaw = "monitoring"
                newlyCreatedRule = existing
            } else {
                let rule = AppLimitRule(
                    appDisplayName: resolvedName,
                    applicationTokenData: tokenData,
                    limitMinutes: 2,
                    limitSeconds: 0,
                    rewardMinutes: 40,
                    isEnabled: true,
                    limitMode: .rewardTime
                )
                modelContext.insert(rule)
                newlyCreatedRule = rule
            }
        }

        if let created = newlyCreatedRule {
            _ = screenTimeManager.reconcile(rules: rules)
            _ = coordinator.saveAndSync(context: modelContext, reason: .ruleAdded)
            ruleToEdit = created
        }
    }
    #endif
}

// MARK: - Subviews & Modifiers

private struct LimitsPresentationsModifier: ViewModifier {
    let rules: [AppLimitRule]
    let modelContext: ModelContext
    let screenTimeManager: ScreenTimeManager
    let coordinator: ScreenTimeMonitoringCoordinator
    let emergencyManager: EmergencyExitManager

    @Binding var ruleToEdit: AppLimitRule?
    @Binding var ruleToDelete: AppLimitRule?
    @Binding var showingEmergencyAlert: Bool
    @Binding var showingAuthRequiredAlert: Bool

    let onEditSheetDismissed: () -> Void
    let onDeleteRule: (AppLimitRule) -> Void

    func body(content: Content) -> some View {
        content
            .sheet(item: $ruleToEdit, onDismiss: onEditSheetDismissed) { rule in
                EditAppLimitSheet(rule: rule)
            }
            .confirmationDialog(
                "Xóa giới hạn?",
                isPresented: Binding(
                    get: { ruleToDelete != nil },
                    set: { if !$0 { ruleToDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: ruleToDelete
            ) { rule in
                Button("Xóa", role: .destructive) {
                    onDeleteRule(rule)
                    ruleToDelete = nil
                }
                Button("Hủy", role: .cancel) {
                    ruleToDelete = nil
                }
            } message: { rule in
                Text("Gỡ giới hạn cho \"\(rule.appDisplayName)\".")
            }
            .alert("Mở khóa khẩn cấp", isPresented: $showingEmergencyAlert) {
                Button("Hủy", role: .cancel) {}
                Button("Mở khóa 15 phút", role: .destructive) {
                    _ = emergencyManager.activateEmergency()
                    screenTimeManager.checkCurrentStatus()
                    coordinator.refreshRegistrationStatus()
                }
            } message: {
                Text("Tạm gỡ chặn 15 phút (còn \(emergencyManager.remainingCountToday)/2 lượt hôm nay).")
            }
            .alert("Cần quyền Screen Time", isPresented: $showingAuthRequiredAlert) {
                Button("Cấp quyền") {
                    Task {
                        _ = try? await screenTimeManager.requestAuthorization()
                    }
                }
                Button("Đóng", role: .cancel) {}
            } message: {
                Text("Cấp quyền Screen Time để chọn ứng dụng cần bảo vệ.")
            }
    }
}

private struct LimitsScrollContentView: View {
    let rules: [AppLimitRule]
    let areAnyEnabled: Bool
    let enabledRulesCount: Int
    let isAuthorized: Bool
    let emergencyRemainingCount: Int
    let coordinator: ScreenTimeMonitoringCoordinator
    let modelContext: ModelContext

    @Binding var isPreWarningEnabled: Bool
    @Binding var preWarningLeadSeconds: Int
    @Binding var shieldQuizQuestionCount: Int

    let onTapAddRule: () -> Void
    let onTapRequestAuthorization: () -> Void
    let onRebindRule: (AppLimitRule) -> Void
    let onEditRule: (AppLimitRule) -> Void
    let onRequestDeleteRule: (AppLimitRule) -> Void
    let onChangeShieldQuizQuestionCount: (Int) -> Void
    let onTogglePreWarning: (Bool) -> Void
    let onChangePreWarningLeadSeconds: (Int) -> Void
    let onToggleAllProtection: (Bool) -> Void
    let onRequestEmergency: () -> Void

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                LimitsHeroStatusCardView(
                    areAnyEnabled: areAnyEnabled,
                    enabledRulesCount: enabledRulesCount,
                    shieldQuizQuestionCount: shieldQuizQuestionCount
                )

                if !isAuthorized {
                    LimitsAuthorizationCardView(onTapAuthorize: onTapRequestAuthorization)
                }

                if rules.isEmpty {
                    LimitsEmptyStateCardView(onTapAdd: onTapAddRule)
                } else {
                    LimitsRulesListSectionView(
                        rules: rules,
                        shieldQuizQuestionCount: shieldQuizQuestionCount,
                        coordinator: coordinator,
                        modelContext: modelContext,
                        onRebindRule: onRebindRule,
                        onEditRule: onEditRule,
                        onRequestDeleteRule: onRequestDeleteRule
                    )
                }

                LimitsGeneralSettingsCardView(
                    rules: rules,
                    areAnyEnabled: areAnyEnabled,
                    isPreWarningEnabled: $isPreWarningEnabled,
                    preWarningLeadSeconds: $preWarningLeadSeconds,
                    shieldQuizQuestionCount: $shieldQuizQuestionCount,
                    emergencyRemainingCount: emergencyRemainingCount,
                    onChangeShieldQuizQuestionCount: onChangeShieldQuizQuestionCount,
                    onTogglePreWarning: onTogglePreWarning,
                    onChangePreWarningLeadSeconds: onChangePreWarningLeadSeconds,
                    onToggleAllProtection: onToggleAllProtection,
                    onRequestEmergency: onRequestEmergency
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .background(Theme.Colors.background.ignoresSafeArea())
    }
}

private struct LimitsHeroStatusCardView: View {
    let areAnyEnabled: Bool
    let enabledRulesCount: Int
    let shieldQuizQuestionCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Lá chắn tập trung")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.20))
                    .clipShape(Capsule())

                Spacer(minLength: 6)

                HStack(spacing: 4) {
                    ScrollingoInlineIcon("checklist", size: 11, color: .white, accentColor: Color(hex: 0xFFC800))
                    Text("Mở khóa: \(shieldQuizQuestionCount) từ")
                        .font(AppTypography.metadataLabel.monospacedDigit())
                        .lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.20))
                .clipShape(Capsule())
            }

            HStack(spacing: 14) {
                TactileIconBadge(
                    systemName: areAnyEnabled ? "shield.checkered" : "shield.slash.fill",
                    color: areAnyEnabled ? Theme.Colors.learningGreen : Theme.Colors.streakOrange,
                    depthColor: areAnyEnabled ? Theme.Colors.learningGreenDepth : Theme.Colors.streakOrangeDepth,
                    size: 48,
                    iconScale: 0.48,
                    depthHeight: 3
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(areAnyEnabled ? "Đang bảo vệ · \(enabledRulesCount) ứng dụng" : "Chưa bật bảo vệ")
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Circle()
                    .fill(areAnyEnabled ? Theme.Colors.learningGreen : Color.white.opacity(0.45))
                    .frame(width: 10, height: 10)
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: areAnyEnabled
                    ? [Theme.Colors.prepBlue, Color(hex: 0x3B82F6)]
                    : [Color(hex: 0x1E293B), Color(hex: 0x334155)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(areAnyEnabled ? Theme.Colors.prepBlueDepth : Color(hex: 0x0F172A))
                .offset(y: 4)
        )
        .padding(.bottom, 4)
        .guidedTourTarget(.limitsFocusShield)
        .accessibilityElement(children: .combine)
    }
}

private struct LimitsAuthorizationCardView: View {
    let onTapAuthorize: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            TactileIconBadge(
                systemName: "hourglass.badge.plus",
                color: Theme.Colors.streakOrange,
                depthColor: Theme.Colors.streakOrangeDepth,
                size: 42,
                iconScale: 0.46,
                depthHeight: 3
            )

            Text("Cấp quyền Screen Time")
                .font(AppTypography.cardTopicTitle)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 6)

            Button(action: onTapAuthorize) {
                Text("Cấp quyền")
                    .font(AppTypography.metadataLabel)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .contentShape(Capsule())
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.prepBlue,
                    depthColor: Theme.Colors.prepBlueDepth,
                    cornerRadius: 18,
                    depthHeight: 2.5
                )
            )
        }
        .padding(14)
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

private struct LimitsEmptyStateCardView: View {
    let onTapAdd: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            TactileIconBadge(
                systemName: "apps.iphone.badge.plus",
                color: Theme.Colors.prepBlue,
                depthColor: Theme.Colors.prepBlueDepth,
                size: 56,
                iconScale: 0.46,
                depthHeight: 4
            )

            Text("Chưa có ứng dụng nào")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)

            Button(action: onTapAdd) {
                HStack(spacing: 8) {
                    ScrollingoInlineIcon("plus.circle.fill", size: 16, color: .white, accentColor: Color(hex: 0xFFC800))
                    Text("Thêm ứng dụng")
                        .font(AppTypography.primaryButton)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: Theme.Colors.prepBlue,
                    depthColor: Theme.Colors.prepBlueDepth,
                    cornerRadius: 16,
                    depthHeight: 4
                )
            )
        }
        .padding(18)
        .frame(maxWidth: .infinity)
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

private struct LimitsRulesListSectionView: View {
    let rules: [AppLimitRule]
    let shieldQuizQuestionCount: Int
    let coordinator: ScreenTimeMonitoringCoordinator
    let modelContext: ModelContext
    let onRebindRule: (AppLimitRule) -> Void
    let onEditRule: (AppLimitRule) -> Void
    let onRequestDeleteRule: (AppLimitRule) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ứng dụng đang giới hạn (\(rules.count))")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.mutedLavender)
                .padding(.leading, 4)

            VStack(spacing: 12) {
                ForEach(rules) { rule in
                    LimitsRuleCardView(
                        rule: rule,
                        shieldQuizQuestionCount: shieldQuizQuestionCount,
                        coordinator: coordinator,
                        modelContext: modelContext,
                        rules: rules,
                        onRebind: { onRebindRule(rule) },
                        onEdit: { onEditRule(rule) },
                        onDelete: { onRequestDeleteRule(rule) }
                    )
                }
            }
        }
    }
}

private struct LimitsRuleCardView: View {
    let rule: AppLimitRule
    let shieldQuizQuestionCount: Int
    let coordinator: ScreenTimeMonitoringCoordinator
    let modelContext: ModelContext
    let rules: [AppLimitRule]
    let onRebind: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let state = coordinator.protectionState(for: rule)
        let pendingForRule = coordinator.pendingChallenges.first {
            $0.appLimitRuleID.lowercased() == rule.id.uuidString.lowercased()
        }
        let isTimeToLearn = (state == .shielded || state == .thresholdReached || state == .quizInProgress || pendingForRule != nil)
        let statusTitle = isTimeToLearn ? "Đến giờ học" : state.title
        let accent = statusColor(for: state, isTimeToLearn: isTimeToLearn)
        let requiredWords = pendingForRule?.requiredQuestionCount ?? shieldQuizQuestionCount

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                LimitsRuleIconView(rule: rule)

                VStack(alignment: .leading, spacing: 4) {
                    LimitsRuleTitleView(rule: rule)

                    HStack(spacing: 5) {
                        Circle()
                            .fill(accent)
                            .frame(width: 7, height: 7)
                        Text(statusTitle)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accent.opacity(0.12))
                    .clipShape(Capsule())
                }

                Spacer(minLength: 4)

                if !rule.applicationTokenData.isEmpty {
                    Toggle("", isOn: Binding(
                        get: { rule.isEnabled },
                        set: { newValue in
                            rule.isEnabled = newValue
                            rule.desiredStateRaw = newValue ? "monitoring" : "paused"
                            rule.appliedStateRaw = newValue ? "active" : "paused"
                            rule.lastModifiedAt = Date()
                            _ = coordinator.saveAndSync(context: modelContext, reason: .ruleToggled)
                        }
                    ))
                    .labelsHidden()
                    .tint(Theme.Colors.learningGreen)
                    .scaleEffect(0.9)
                    .fixedSize()
                    .accessibilityLabel("Bật giới hạn cho \(rule.appDisplayName)")
                }

                Button(action: state == .needsApplicationSelection ? onRebind : onEdit) {
                    Text(state == .needsApplicationSelection ? "Chọn" : "Sửa")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption))
                        .foregroundStyle(Theme.Colors.prepBlue)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Theme.Colors.prepBlueTint)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button(action: onDelete) {
                    ScrollingoInlineIcon("trash", size: 13, color: Theme.Colors.softRedError)
                        .frame(width: 30, height: 30)
                        .background(Theme.Colors.coralRedTint)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Xóa giới hạn \(rule.appDisplayName)")
            }

            HStack(spacing: 10) {
                LimitsRuleMetricTileView(
                    icon: "hourglass",
                    iconColor: Theme.Colors.prepBlue,
                    tint: Theme.Colors.prepBlueTint,
                    label: "Giới hạn",
                    value: formatDuration(seconds: rule.limitDurationSeconds),
                    valueColor: Theme.Colors.adaptivePrimaryText
                )

                LimitsRuleMetricTileView(
                    icon: "gift.fill",
                    iconColor: Theme.Colors.learningGreen,
                    tint: Theme.Colors.learningGreenTint,
                    label: "Thưởng Quiz",
                    value: "+\(formatDuration(seconds: rule.rewardDurationSeconds))",
                    valueColor: Theme.Colors.learningGreenDepth
                )
            }

            if isTimeToLearn {
                Button {
                    if let pendingForRule {
                        coordinator.requestOpenQuiz(for: pendingForRule)
                    } else if let firstChallenge = coordinator.pendingChallenges.first {
                        coordinator.requestOpenQuiz(for: firstChallenge)
                    } else {
                        let fallback = SharedScreenTimeStore.shared.upsertPendingChallenge(
                            ruleID: rule.id.uuidString.lowercased(),
                            tokenData: rule.applicationTokenData,
                            appDisplayName: rule.appDisplayName,
                            monitoringEventID: MonitoringConfiguration.eventName(for: rule.id),
                            requiredQuestionCount: shieldQuizQuestionCount,
                            rewardDurationSeconds: rule.rewardDurationSeconds
                        )
                        coordinator.refreshPendingChallenges(rules: rules, autoPresentIfRequested: false)
                        coordinator.requestOpenQuiz(for: fallback)
                    }
                } label: {
                    HStack(spacing: 6) {
                        ScrollingoInlineIcon("play.fill", size: 13, color: .white)
                        Text("Làm \(requiredWords) từ để mở khóa")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 14.5, relativeTo: .subheadline))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.learningGreen,
                        depthColor: Theme.Colors.learningGreenDepth,
                        cornerRadius: 14,
                        depthHeight: 3
                    )
                )
            }
        }
        .padding(14)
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

    private func formatDuration(seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        if s == 0 {
            return "\(m) phút"
        }
        return "\(m)p \(s)s"
    }

    private func statusColor(for state: RuleProtectionState, isTimeToLearn: Bool) -> Color {
        if isTimeToLearn { return Theme.Colors.softRedError }
        switch state {
        case .monitoring, .warning:
            return Theme.Colors.learningGreen
        case .temporarilyUnlocked, .rewardActive:
            return Theme.Colors.prepBlue
        case .thresholdReached, .shielded, .quizInProgress:
            return Theme.Colors.softRedError
        case .needsApplicationSelection, .needsAuthorization, .ready:
            return Theme.Colors.amberWarning
        case .paused:
            return Theme.Colors.mutedLavender
        case .error:
            return Theme.Colors.softRedError
        }
    }
}

private struct LimitsRuleMetricTileView: View {
    let icon: String
    let iconColor: Color
    let tint: Color
    let label: String
    let value: String
    let valueColor: Color

    var body: some View {
        HStack(spacing: 8) {
            ScrollingoInlineIcon(icon, size: 15, color: iconColor)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(AppTypography.custom(.notoSansSemiBold, size: 10.5, relativeTo: .caption2))
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .lineLimit(1)
                Text(value)
                    .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline, monospacedDigits: true))
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(tint)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

private struct LimitsRuleIconView: View {
    let rule: AppLimitRule

    var body: some View {
        #if canImport(FamilyControls)
        if let token = rule.applicationToken {
            Label(token)
                .labelStyle(.iconOnly)
                .scaleEffect(1.35)
                .frame(width: 44, height: 44)
                .background(Theme.Colors.background)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.Colors.cardBorder, lineWidth: 1)
                )
        } else {
            fallbackIcon
        }
        #else
        fallbackIcon
        #endif
    }

    private var fallbackIcon: some View {
        TactileIconBadge(
            systemName: "app.badge.checkmark",
            color: Theme.Colors.prepBlue,
            depthColor: Theme.Colors.prepBlueDepth,
            size: 44,
            iconScale: 0.46,
            depthHeight: 3
        )
    }
}

private struct LimitsRuleTitleView: View {
    let rule: AppLimitRule

    var body: some View {
        #if canImport(FamilyControls)
        if let token = rule.applicationToken {
            Label(token)
                .labelStyle(.titleOnly)
                .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .lineLimit(1)
        } else {
            Text(rule.appDisplayName)
                .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                .lineLimit(1)
        }
        #else
        Text(rule.appDisplayName)
            .font(AppTypography.custom(.montserratSemiBold, size: 16, relativeTo: .headline))
            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
            .lineLimit(1)
        #endif
    }
}

private struct LimitsGeneralSettingsCardView: View {
    let rules: [AppLimitRule]
    let areAnyEnabled: Bool
    @Binding var isPreWarningEnabled: Bool
    @Binding var preWarningLeadSeconds: Int
    @Binding var shieldQuizQuestionCount: Int
    let emergencyRemainingCount: Int
    let onChangeShieldQuizQuestionCount: (Int) -> Void
    let onTogglePreWarning: (Bool) -> Void
    let onChangePreWarningLeadSeconds: (Int) -> Void
    let onToggleAllProtection: (Bool) -> Void
    let onRequestEmergency: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tùy chỉnh bảo vệ")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(Theme.Colors.mutedLavender)
                .padding(.leading, 4)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    LimitsRowIconView(systemName: "checkmark.bubble.fill", color: Theme.Colors.learningGreen)
                    Text("Số từ mở khóa mỗi lần")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Picker(
                        "Số từ mở khóa mỗi lần",
                        selection: Binding(
                            get: { shieldQuizQuestionCount },
                            set: { newCount in
                                shieldQuizQuestionCount = newCount
                                onChangeShieldQuizQuestionCount(newCount)
                            }
                        )
                    ) {
                        ForEach(SharedScreenTimeStore.supportedShieldQuizQuestionCounts, id: \.self) { count in
                            Text("\(count) từ").tag(count)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.Colors.adaptivePrimaryText)
                    .accessibilityIdentifier("limits_quiz_question_count_picker")
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)

                Divider().padding(.leading, 54)

                HStack(spacing: 12) {
                    LimitsRowIconView(systemName: "bell.badge.fill", color: Theme.Colors.prepBlue)
                    Text("Cảnh báo sắp hết giờ")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { isPreWarningEnabled },
                            set: { newValue in
                                isPreWarningEnabled = newValue
                                onTogglePreWarning(newValue)
                            }
                        )
                    )
                    .labelsHidden()
                    .tint(Theme.Colors.prepBlue)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)

                if isPreWarningEnabled {
                    Divider().padding(.leading, 54)

                    HStack(spacing: 12) {
                        LimitsRowIconView(systemName: "timer", color: Theme.Colors.amberWarning)
                        Text("Nhắc trước")
                            .font(AppTypography.settingsLabel)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Spacer()
                        Picker(
                            "Nhắc trước",
                            selection: Binding(
                                get: { preWarningLeadSeconds },
                                set: { newSeconds in
                                    preWarningLeadSeconds = newSeconds
                                    onChangePreWarningLeadSeconds(newSeconds)
                                }
                            )
                        ) {
                            Text("30 giây").tag(30)
                            Text("1 phút").tag(60)
                            Text("2 phút").tag(120)
                            Text("5 phút").tag(300)
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.Colors.adaptivePrimaryText)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                }

                Divider().padding(.leading, 54)

                HStack(spacing: 12) {
                    LimitsRowIconView(systemName: "shield.lefthalf.filled", color: Theme.Colors.prepBlue)
                    Text("Bảo vệ tất cả")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { areAnyEnabled },
                            set: { newValue in
                                onToggleAllProtection(newValue)
                            }
                        )
                    )
                    .labelsHidden()
                    .tint(Theme.Colors.learningGreen)
                    .disabled(rules.isEmpty)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)

                Divider().padding(.leading, 54)

                Button(action: onRequestEmergency) {
                    HStack(spacing: 12) {
                        LimitsRowIconView(systemName: "exclamationmark.triangle.fill", color: Theme.Colors.coralRed)
                        Text("Thoát khẩn cấp")
                            .font(Theme.Typography.bodyBold)
                            .foregroundStyle(Theme.Colors.softRedError)
                        Spacer()
                        Text("Còn \(emergencyRemainingCount)/2")
                            .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2, monospacedDigits: true))
                            .foregroundStyle(Theme.Colors.softRedError)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Theme.Colors.coralRedTint)
                            .clipShape(Capsule())
                    }
                    .padding(.vertical, 11)
                    .padding(.horizontal, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(emergencyRemainingCount == 0)
            }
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

private struct LimitsRowIconView: View {
    let systemName: String
    let color: Color

    var body: some View {
        TactileIconBadge(
            systemName: systemName,
            color: color,
            depthColor: TactileIconBadge.depth(for: color),
            size: 32,
            iconScale: 0.46,
            cornerRadiusRatio: 0.30,
            depthHeight: 2.5
        )
    }
}
