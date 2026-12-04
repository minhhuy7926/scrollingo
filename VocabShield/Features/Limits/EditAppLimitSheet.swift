import SwiftUI
import SwiftData
#if canImport(FamilyControls)
import FamilyControls
#endif
#if canImport(ManagedSettings)
import ManagedSettings
#endif

// MARK: - Cài đặt giới hạn ứng dụng (Scrollingo)
public struct EditAppLimitSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var screenTimeManager = ScreenTimeManager.shared
    @ObservedObject private var coordinator = ScreenTimeMonitoringCoordinator.shared

    let rule: AppLimitRule

    // Canonical time representation: Phút & Giây (hỗ trợ cả điền số trực tiếp, Stepper và Preset)
    @State private var limitMinutes: Int
    @State private var limitSeconds: Int
    @State private var limitMinutesText: String
    @State private var limitSecondsText: String
    @State private var rewardMinutes: Int
    @State private var rewardSeconds: Int
    @State private var rewardMinutesText: String
    @State private var rewardSecondsText: String
    @State private var isPreWarningEnabled: Bool
    @State private var preWarningLeadSeconds: Int
    @State private var shieldQuizQuestionCount: Int
    @State private var showingDeleteConfirmation: Bool = false
    @FocusState private var isInputFocused: Bool
    #if canImport(FamilyControls)
    @State private var activitySelection = FamilyActivitySelection()
    @State private var showingFamilyPicker = false
    #endif

    public init(rule: AppLimitRule) {
        self.rule = rule
        _limitMinutes = State(initialValue: rule.limitMinutes)
        _limitSeconds = State(initialValue: rule.limitSecondsRemainder)
        _limitMinutesText = State(initialValue: "\(rule.limitMinutes)")
        _limitSecondsText = State(initialValue: "\(rule.limitSecondsRemainder)")
        _rewardMinutes = State(initialValue: rule.rewardMinutes)
        _rewardSeconds = State(initialValue: rule.rewardSecondsRemainder)
        _rewardMinutesText = State(initialValue: "\(rule.rewardMinutes)")
        _rewardSecondsText = State(initialValue: "\(rule.rewardSecondsRemainder)")
        _isPreWarningEnabled = State(initialValue: SharedScreenTimeStore.shared.isPreWarningEnabled)
        _preWarningLeadSeconds = State(initialValue: SharedScreenTimeStore.shared.preWarningLeadSeconds)
        _shieldQuizQuestionCount = State(initialValue: SharedScreenTimeStore.shared.shieldQuizQuestionCount)
    }

    private func applyLimitPreset(minutes: Int, seconds: Int = 0) {
        isInputFocused = false
        limitMinutes = minutes
        limitSeconds = seconds
        limitMinutesText = "\(minutes)"
        limitSecondsText = "\(seconds)"
    }

    private func applyRewardPreset(minutes: Int, seconds: Int = 0) {
        isInputFocused = false
        rewardMinutes = minutes
        rewardSeconds = seconds
        rewardMinutesText = "\(minutes)"
        rewardSecondsText = "\(seconds)"
    }

    private var totalLimitSeconds: Int {
        (limitMinutes * 60) + limitSeconds
    }

    private var totalRewardSeconds: Int {
        (rewardMinutes * 60) + rewardSeconds
    }

    private var isConfigurationValid: Bool {
        totalLimitSeconds >= 60 && totalRewardSeconds >= 60
    }

    public var body: some View {
        NavigationStack {
            Form {
                // 1. Ứng dụng mục tiêu
                Section("Ứng dụng mục tiêu") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            #if canImport(FamilyControls) && canImport(ManagedSettings)
                            if let token = rule.applicationToken {
                                Label(token)
                                    .labelStyle(.iconOnly)
                                    .frame(width: 44, height: 44)
                                    .background(Color(hex: 0xF3F4F6))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                VStack(alignment: .leading, spacing: 3) {
                                    Label(token)
                                        .labelStyle(.titleOnly)
                                        .font(Theme.Typography.headline)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                    Text(ruleStatusSubtitle)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(rule.isEnabled && screenTimeManager.isAuthorized() ? Theme.Colors.emeraldSuccess : Theme.Colors.royalViolet)
                                }
                            } else {
                                fallbackHeader
                            }
                            #else
                            fallbackHeader
                            #endif
                        }

                        if rule.applicationToken == nil {
                            Button {
                                showingFamilyPicker = true
                            } label: {
                                HStack(spacing: 6) {
                                    ScrollingoInlineIcon("apps.iphone", size: 14, color: Theme.Colors.champagneGold)
                                    Text("Chọn ứng dụng trên iPhone")
                                        .font(AppTypography.metadataLabel)
                                }
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.champagneGold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Theme.Colors.midnightIndigo)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // 2. Thời gian trước khi học (Cho phép điền trực tiếp số phút/giây + Stepper + Preset chuẩn)
                Section("Thời gian trước khi học") {
                    HStack {
                        Text("Tổng thời lượng:")
                            .font(Theme.Typography.body)
                            .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        Spacer()
                        Text(String(format: "%02d phút %02d giây", limitMinutes, limitSeconds))
                            .font(AppTypography.playbackClock)
                            .foregroundStyle(Theme.Colors.champagneGold)
                    }

                    // Ô điền trực tiếp số phút & số giây bằng bàn phím số
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Phút")
                                .font(Theme.Typography.tiny)
                                .foregroundStyle(Theme.Colors.royalViolet)
                            HStack(spacing: 6) {
                                TextField("Phút", text: $limitMinutesText)
                                    .keyboardType(.numberPad)
                                    .focused($isInputFocused)
                                    .font(AppTypography.custom(.montserratSemiBold, size: 18, relativeTo: .headline, monospacedDigits: true))
                                    .foregroundStyle(Theme.Colors.midnightIndigo)
                                    .multilineTextAlignment(.center)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 10)
                                    .background(Color(hex: 0xF3F4F6))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .onChange(of: limitMinutesText) { _, newValue in
                                        let filtered = newValue.filter(\.isNumber)
                                        if filtered != newValue { limitMinutesText = filtered }
                                        let val = min(240, max(0, Int(filtered) ?? 0))
                                        if limitMinutes != val { limitMinutes = val }
                                    }
                                Text("phút")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Giây")
                                .font(Theme.Typography.tiny)
                                .foregroundStyle(Theme.Colors.royalViolet)
                            HStack(spacing: 6) {
                                TextField("Giây", text: $limitSecondsText)
                                    .keyboardType(.numberPad)
                                    .focused($isInputFocused)
                                    .font(AppTypography.custom(.montserratSemiBold, size: 18, relativeTo: .headline, monospacedDigits: true))
                                    .foregroundStyle(Theme.Colors.midnightIndigo)
                                    .multilineTextAlignment(.center)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 10)
                                    .background(Color(hex: 0xF3F4F6))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .onChange(of: limitSecondsText) { _, newValue in
                                        let filtered = newValue.filter(\.isNumber)
                                        if filtered != newValue { limitSecondsText = filtered }
                                        let val = min(59, max(0, Int(filtered) ?? 0))
                                        if limitSeconds != val { limitSeconds = val }
                                    }
                                Text("giây")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    // Điều chỉnh phút (0–240 phút)
                    Stepper("Tăng/giảm phút: \(limitMinutes) phút", value: Binding(
                        get: { limitMinutes },
                        set: { newVal in
                            limitMinutes = newVal
                            limitMinutesText = "\(newVal)"
                        }
                    ), in: 0...240, step: 1)

                    // Điều chỉnh giây (0–59 giây)
                    Stepper("Tăng/giảm giây: \(limitSeconds) giây", value: Binding(
                        get: { limitSeconds },
                        set: { newVal in
                            limitSeconds = newVal
                            limitSecondsText = "\(newVal)"
                        }
                    ), in: 0...59, step: 5)

                    // Các preset chọn nhanh — BẮT BUỘC dùng .buttonStyle(.borderless) để Form không kích hoạt cả hàng sang 60m!
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach([1, 2, 3, 5, 10, 15, 30, 45, 60], id: \.self) { preset in
                                Button {
                                    applyLimitPreset(minutes: preset, seconds: 0)
                                } label: {
                                    Text("\(preset)m")
                                        .font(Theme.Typography.caption.bold())
                                        .foregroundStyle(limitMinutes == preset && limitSeconds == 0 ? Theme.Colors.ivoryWhite : Theme.Colors.midnightIndigo)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(limitMinutes == preset && limitSeconds == 0 ? Theme.Colors.midnightIndigo : Color(hex: 0xEEEDEA))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                    .padding(.top, 4)

                    if totalLimitSeconds < 60 {
                        Text("Thời gian giới hạn tối thiểu là 1 phút.")
                            .font(Theme.Typography.tiny)
                            .foregroundStyle(Theme.Colors.softRedError)
                    }
                }

                // 2.5. Nhắc trước & Quiz mở khóa
                Section("Nhắc nhở & Quiz mở khóa") {
                    Picker("Số từ mỗi lần mở khóa", selection: $shieldQuizQuestionCount) {
                        ForEach(SharedScreenTimeStore.supportedShieldQuizQuestionCounts, id: \.self) { count in
                            Text("\(count) từ").tag(count)
                        }
                    }

                    Toggle("Bật thông báo nhắc trước", isOn: $isPreWarningEnabled)
                        .tint(Theme.Colors.champagneGold)

                    if isPreWarningEnabled {
                        Picker("Thời gian nhắc", selection: $preWarningLeadSeconds) {
                            Text("Trước 30 giây").tag(30)
                            Text("Trước 1 phút").tag(60)
                            Text("Trước 2 phút").tag(120)
                            Text("Trước 5 phút").tag(300)
                        }
                    }
                }

                // 3. Thời gian thưởng sau Quiz
                Section("Thời gian thưởng sau Quiz") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Thời gian thưởng:")
                                .font(Theme.Typography.body)
                                .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                            Spacer()
                            Text(String(format: "%02d phút %02d giây", rewardMinutes, rewardSeconds))
                                .font(AppTypography.playbackClock)
                                .foregroundStyle(Theme.Colors.emeraldSuccess)
                        }

                        // Ô điền trực tiếp số phút & số giây thưởng
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Phút thưởng (1–240)")
                                    .font(Theme.Typography.tiny)
                                    .foregroundStyle(Theme.Colors.royalViolet)
                                HStack(spacing: 6) {
                                    TextField("Phút", text: $rewardMinutesText)
                                        .keyboardType(.numberPad)
                                        .focused($isInputFocused)
                                        .font(AppTypography.custom(.montserratSemiBold, size: 18, relativeTo: .headline, monospacedDigits: true))
                                        .foregroundStyle(Theme.Colors.midnightIndigo)
                                        .multilineTextAlignment(.center)
                                        .padding(.vertical, 8)
                                        .padding(.horizontal, 10)
                                        .background(Color(hex: 0xF3F4F6))
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .onChange(of: rewardMinutesText) { _, newValue in
                                            let filtered = newValue.filter(\.isNumber)
                                            if filtered != newValue { rewardMinutesText = filtered }
                                            let val = min(240, max(0, Int(filtered) ?? 0))
                                            if rewardMinutes != val { rewardMinutes = val }
                                        }
                                    Text("phút")
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                }
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Giây thưởng (0–59)")
                                    .font(Theme.Typography.tiny)
                                    .foregroundStyle(Theme.Colors.royalViolet)
                                HStack(spacing: 6) {
                                    TextField("Giây", text: $rewardSecondsText)
                                        .keyboardType(.numberPad)
                                        .focused($isInputFocused)
                                        .font(AppTypography.custom(.montserratSemiBold, size: 18, relativeTo: .headline, monospacedDigits: true))
                                        .foregroundStyle(Theme.Colors.midnightIndigo)
                                        .multilineTextAlignment(.center)
                                        .padding(.vertical, 8)
                                        .padding(.horizontal, 10)
                                        .background(Color(hex: 0xF3F4F6))
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .onChange(of: rewardSecondsText) { _, newValue in
                                            let filtered = newValue.filter(\.isNumber)
                                            if filtered != newValue { rewardSecondsText = filtered }
                                            let val = min(59, max(0, Int(filtered) ?? 0))
                                            if rewardSeconds != val { rewardSeconds = val }
                                        }
                                    Text("giây")
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                                }
                            }
                        }
                        .padding(.vertical, 2)

                        Stepper("Phút thưởng: \(rewardMinutes) phút", value: Binding(
                            get: { rewardMinutes },
                            set: { newVal in
                                rewardMinutes = newVal
                                rewardMinutesText = "\(newVal)"
                            }
                        ), in: 1...240, step: 5)

                        Stepper("Giây thưởng: \(rewardSeconds) giây", value: Binding(
                            get: { rewardSeconds },
                            set: { newVal in
                                rewardSeconds = newVal
                                rewardSecondsText = "\(newVal)"
                            }
                        ), in: 0...59, step: 5)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach([5, 15, 30, 40, 60, 90], id: \.self) { preset in
                                    Button {
                                        applyRewardPreset(minutes: preset, seconds: 0)
                                    } label: {
                                        Text("\(preset)m")
                                            .font(Theme.Typography.caption.bold())
                                            .foregroundStyle(rewardMinutes == preset && rewardSeconds == 0 ? Theme.Colors.ivoryWhite : Theme.Colors.midnightIndigo)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(rewardMinutes == preset && rewardSeconds == 0 ? Theme.Colors.midnightIndigo : Color(hex: 0xEEEDEA))
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }

                // 4. Xóa giới hạn
                Section {
                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            ScrollingoInlineIcon("trash", size: 16, color: Theme.Colors.softRedError)
                            Text("Xóa giới hạn ứng dụng này")
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Cài đặt giới hạn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saveChanges()
                    }
                    .bold()
                    .disabled(!isConfigurationValid)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Xong") {
                        isInputFocused = false
                    }
                    .font(Theme.Typography.caption.bold())
                    .foregroundStyle(Theme.Colors.midnightIndigo)
                }
            }
            .confirmationDialog("Xóa giới hạn?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
                Button("Xóa", role: .destructive) {
                    deleteRule()
                }
                Button("Hủy", role: .cancel) {}
            } message: {
                Text("Ứng dụng này sẽ không còn bị giới hạn.")
            }
            #if canImport(FamilyControls)
            .familyActivityPicker(isPresented: $showingFamilyPicker, selection: $activitySelection)
            .onChange(of: activitySelection) { _, newSelection in
                if let token = newSelection.applicationTokens.first,
                   let data = try? PropertyListEncoder().encode(token) {
                    rule.applicationTokenData = data
                    rule.isEnabled = true
                    rule.appliedStateRaw = "active"
                    rule.lastModifiedAt = Date()
                    _ = coordinator.saveAndSync(context: modelContext, reason: .ruleRebound)
                }
            }
            #endif
        }
    }

    private var ruleStatusSubtitle: String {
        if rule.applicationToken == nil { return "Cần chọn lại ứng dụng" }
        if !screenTimeManager.isAuthorized() { return "Cần cấp quyền Screen Time" }
        if !rule.isEnabled { return "Đã tắt" }
        return coordinator.isActivityRegistered ? "Đang giám sát" : "Sẵn sàng (nhấn Lưu để áp dụng)"
    }

    private var fallbackHeader: some View {
        HStack(spacing: 12) {
            ScrollingoInlineIcon("exclamationmark.triangle.fill", size: 24, color: Theme.Colors.amberWarning)
                .frame(width: 44, height: 44)
                .background(Theme.Colors.amberWarning.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(rule.appDisplayName)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                Text("Cần chọn lại ứng dụng")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.amberWarning)
            }
        }
    }

    private func saveChanges() {
        isInputFocused = false
        if let parsedLimMin = Int(limitMinutesText.filter(\.isNumber)) {
            limitMinutes = min(240, max(0, parsedLimMin))
        }
        if let parsedLimSec = Int(limitSecondsText.filter(\.isNumber)) {
            limitSeconds = min(59, max(0, parsedLimSec))
        }
        if let parsedRewMin = Int(rewardMinutesText.filter(\.isNumber)) {
            rewardMinutes = min(240, max(1, parsedRewMin))
        }
        if let parsedRewSec = Int(rewardSecondsText.filter(\.isNumber)) {
            rewardSeconds = min(59, max(0, parsedRewSec))
        }

        let store = SharedScreenTimeStore.shared
        let warningChanged = store.isPreWarningEnabled != isPreWarningEnabled
            || store.preWarningLeadSeconds != preWarningLeadSeconds
        store.isPreWarningEnabled = isPreWarningEnabled
        store.preWarningLeadSeconds = preWarningLeadSeconds
        store.shieldQuizQuestionCount = shieldQuizQuestionCount
        store.updatePendingChallengesQuestionCount(shieldQuizQuestionCount)

        let changed = rule.limitDurationSeconds != totalLimitSeconds
            || rule.rewardDurationSeconds != totalRewardSeconds
            || rule.limitMode != .rewardTime
            || warningChanged
        rule.limitDurationSeconds = totalLimitSeconds
        rule.rewardDurationSeconds = totalRewardSeconds
        rule.limitMode = .rewardTime
        if changed {
            rule.lastModifiedAt = Date()
        }

        let allRules = (try? modelContext.fetch(FetchDescriptor<AppLimitRule>())) ?? [rule]
        _ = screenTimeManager.reconcile(rules: allRules)
        SharedScreenTimeStore.shared.clearAllRuleUnlockWindows()
        UnlockSessionManager.shared.stopUnlockSession()
        SharedScreenTimeStore.shared.markStopped()
        _ = ScreenTimeMonitoringCoordinator.shared.saveAndSync(
            context: modelContext,
            reason: .ruleEdited
        )
        dismiss()
    }

    private func deleteRule() {
        modelContext.delete(rule)
        _ = ScreenTimeMonitoringCoordinator.shared.saveAndSync(
            context: modelContext,
            reason: .ruleDeleted
        )
        let remainingRules = (try? modelContext.fetch(FetchDescriptor<AppLimitRule>())) ?? []
        _ = screenTimeManager.reconcile(rules: remainingRules)
        dismiss()
    }

    private func iconForApp(name: String) -> String {
        switch name.lowercased() {
        case "tiktok": return "play.rectangle.fill"
        case "instagram": return "camera.fill"
        case "youtube": return "play.tv.fill"
        case "facebook": return "person.2.fill"
        default: return "app.fill"
        }
    }
}
