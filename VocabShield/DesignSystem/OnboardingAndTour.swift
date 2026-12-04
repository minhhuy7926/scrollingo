import SwiftUI
import SwiftData

// MARK: - V42.0 Per-Account Onboarding Store & Interactive Guided Tour (EduPetal Architecture)

public enum OnboardingStatus: String, Sendable, Equatable {
    case notStarted
    case completed
    case skipped
    case existingUserBypassed
}

public enum GuidedTourStatus: String, Sendable, Equatable {
    case notStarted
    case completed
    case skipped
}

public enum GuidedTourTargetID: String, Hashable, CaseIterable, Sendable {
    case homeHeroOverview
    case homeStudyActions
    case homeCollectionsToolbar
    case limitsFocusShield
    case settingsReplayGuide
}

public enum GuidedTourFallbackRegion: String, Sendable, Equatable {
    case upperCard
    case middleActions
    case lowerContent
}

public struct GuidedTourTargetPreferenceKey: PreferenceKey {
    public static var defaultValue: [GuidedTourTargetID: Anchor<CGRect>] { [:] }

    public static func reduce(
        value: inout [GuidedTourTargetID: Anchor<CGRect>],
        nextValue: () -> [GuidedTourTargetID: Anchor<CGRect>]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

public extension View {
    /// Gắn mốc neo (spotlight anchor) cho một thành phần giao diện thật trong Guided Tour
    func guidedTourTarget(_ id: GuidedTourTargetID, active: Bool = true) -> some View {
        anchorPreference(key: GuidedTourTargetPreferenceKey.self, value: .bounds) { anchor in
            active ? [id: anchor] : [:]
        }
    }
}

public struct GuidedTourStep: Identifiable, Sendable, Equatable {
    public let id: String
    public let index: Int
    public let targetTab: AppTab
    public let primaryTarget: GuidedTourTargetID
    public let fallbackRegion: GuidedTourFallbackRegion
    public let title: String
    public let body: String

    public init(
        id: String,
        index: Int,
        targetTab: AppTab,
        primaryTarget: GuidedTourTargetID,
        fallbackRegion: GuidedTourFallbackRegion,
        title: String,
        body: String
    ) {
        self.id = id
        self.index = index
        self.targetTab = targetTab
        self.primaryTarget = primaryTarget
        self.fallbackRegion = fallbackRegion
        self.title = title
        self.body = body
    }
}

/// Quản lý trạng thái Onboarding 3 bước theo từng tài khoản (`ownerId`) và hỗ trợ xem lại (Replay) từ Cài đặt bất cứ lúc nào.
@MainActor
public final class ScrollingoOnboardingStore: ObservableObject {
    public static let shared = ScrollingoOnboardingStore()

    private let userDefaults: UserDefaults
    @Published public private(set) var stateVersion: Int = 0
    @Published public var isPresentingAutoOnboarding: Bool = false
    @Published public var isPresentingReplayOnboarding: Bool = false

    public var isPresentingAnyOnboarding: Bool {
        isPresentingAutoOnboarding || isPresentingReplayOnboarding
    }

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    private func normalizedOwner(_ ownerId: String) -> String {
        let trimmed = ownerId.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "guest_local" : trimmed
    }

    private func statusKey(for ownerId: String) -> String {
        "scrollingo.onboarding.status.\(normalizedOwner(ownerId))"
    }

    private func eligibilityV2Key(for ownerId: String) -> String {
        "scrollingo.onboarding.v2_evaluated.\(normalizedOwner(ownerId))"
    }

    public static func hasRealUserLearningActivity(
        in context: ModelContext,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let reviewCount = (try? context.fetchCount(FetchDescriptor<ReviewRecord>())) ?? 0
        if reviewCount > 0 { return true }
        let topics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        if topics.contains(where: { !$0.isBuiltIn && !$0.isForumFlashCollection }) {
            return true
        }
        if ActiveLearningSessionStore.load(defaults: defaults) != nil {
            return true
        }
        return false
    }

    public func onboardingStatus(for ownerId: String) -> OnboardingStatus {
        let raw = userDefaults.string(forKey: statusKey(for: ownerId))
        return raw.flatMap(OnboardingStatus.init(rawValue:)) ?? .notStarted
    }

    public func hasFinishedOrBypassedOnboarding(for ownerId: String) -> Bool {
        onboardingStatus(for: ownerId) != .notStarted
    }

    public func shouldExpectFirstTimeOnboarding(
        for ownerId: String,
        hasExistingAccountData: Bool
    ) -> Bool {
        guard !hasExistingAccountData else { return false }
        let status = onboardingStatus(for: ownerId)
        if status == .notStarted { return true }
        if status == .existingUserBypassed && !userDefaults.bool(forKey: eligibilityV2Key(for: ownerId)) {
            return true
        }
        return false
    }

    @discardableResult
    public func evaluateInitialEligibility(
        ownerId: String,
        hasExistingAccountData: Bool,
        isTestLaunch: Bool = false
    ) -> Bool {
        if isTestLaunch {
            return false
        }

        let currentStatus = onboardingStatus(for: ownerId)
        if currentStatus == .completed || currentStatus == .skipped {
            return false
        }

        let v2Key = eligibilityV2Key(for: ownerId)
        if currentStatus == .existingUserBypassed {
            if userDefaults.bool(forKey: v2Key) {
                return false
            }
            if hasExistingAccountData {
                userDefaults.set(true, forKey: v2Key)
                return false
            }
            // Phục hồi người dùng lần đầu từng bị bypass nhầm bởi dữ liệu mẫu seed sẵn trước V42.0
        }

        userDefaults.set(true, forKey: v2Key)

        if hasExistingAccountData {
            userDefaults.set(OnboardingStatus.existingUserBypassed.rawValue, forKey: statusKey(for: ownerId))
            userDefaults.set(true, forKey: "hasCompletedOnboarding")
            stateVersion += 1
            return false
        }

        guard !isPresentingReplayOnboarding else { return false }
        isPresentingAutoOnboarding = true
        stateVersion += 1
        return true
    }

    public func completeOnboarding(for ownerId: String, isReplay: Bool) {
        isPresentingAutoOnboarding = false
        isPresentingReplayOnboarding = false
        if !isReplay {
            userDefaults.set(OnboardingStatus.completed.rawValue, forKey: statusKey(for: ownerId))
            userDefaults.set(true, forKey: eligibilityV2Key(for: ownerId))
            userDefaults.set(true, forKey: "hasCompletedOnboarding")
        }
        stateVersion += 1
    }

    public func skipOnboarding(for ownerId: String, isReplay: Bool) {
        isPresentingAutoOnboarding = false
        isPresentingReplayOnboarding = false
        if !isReplay {
            userDefaults.set(OnboardingStatus.skipped.rawValue, forKey: statusKey(for: ownerId))
            userDefaults.set(true, forKey: eligibilityV2Key(for: ownerId))
            userDefaults.set(true, forKey: "hasCompletedOnboarding")
        }
        stateVersion += 1
    }

    public func requestOnboardingReplay() {
        isPresentingAutoOnboarding = false
        isPresentingReplayOnboarding = true
        stateVersion += 1
    }

    public func resetTransientPresentationState() {
        isPresentingAutoOnboarding = false
        isPresentingReplayOnboarding = false
        stateVersion += 1
    }
}

/// Điều phối viên trung tâm cho Guided Tour nhảy giữa các tab thật (`Trang chủ` → `Giới hạn` → `Cài đặt`) của Scrollingo.
@MainActor
public final class GuidedTourController: ObservableObject {
    public static let shared = GuidedTourController()

    private let userDefaults: UserDefaults
    private let onboardingStore: ScrollingoOnboardingStore

    @Published public private(set) var stateVersion: Int = 0
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var isReplayMode: Bool = false
    @Published public private(set) var currentStepIndex: Int = 0
    @Published public private(set) var activeOwnerId: String? = nil
    @Published public var requestedTab: AppTab? = nil

    public init(
        userDefaults: UserDefaults = .standard,
        onboardingStore: ScrollingoOnboardingStore? = nil
    ) {
        self.userDefaults = userDefaults
        self.onboardingStore = onboardingStore ?? .shared
    }

    public let steps: [GuidedTourStep] = [
        GuidedTourStep(
            id: "homeHeroOverview",
            index: 0,
            targetTab: .home,
            primaryTarget: .homeHeroOverview,
            fallbackRegion: .upperCard,
            title: "Chọn cấp độ & Theo dõi chuỗi",
            body: "Chọn cấp độ A1–C2 để lọc bài học và giữ chuỗi ngày học liên tiếp."
        ),
        GuidedTourStep(
            id: "homeStudyActions",
            index: 1,
            targetTab: .home,
            primaryTarget: .homeStudyActions,
            fallbackRegion: .middleActions,
            title: "Học kết hợp & 4 bậc ghi nhớ",
            body: "Nhấn Tiếp tục học để học từ mới trộn ôn cũ; vào tab Luyện tập để lật thẻ và nói."
        ),
        GuidedTourStep(
            id: "homeCollectionsToolbar",
            index: 2,
            targetTab: .home,
            primaryTarget: .homeCollectionsToolbar,
            fallbackRegion: .lowerContent,
            title: "Bộ từ & Chủ đề",
            body: "Bật bộ từ yêu thích để đưa vào bài học hoặc tự tạo bộ từ riêng."
        ),
        GuidedTourStep(
            id: "limitsFocusShield",
            index: 3,
            targetTab: .limits,
            primaryTarget: .limitsFocusShield,
            fallbackRegion: .upperCard,
            title: "Giới hạn ứng dụng",
            body: "Đặt giờ giới hạn ứng dụng giải trí, mở khóa bằng cách trả lời từ vựng."
        ),
        GuidedTourStep(
            id: "settingsReplayGuide",
            index: 4,
            targetTab: .settings,
            primaryTarget: .settingsReplayGuide,
            fallbackRegion: .lowerContent,
            title: "Tùy chỉnh & Xem lại hướng dẫn",
            body: "Đổi giọng US/UK, mục tiêu ngày và mở lại hướng dẫn bất cứ lúc nào."
        )
    ]

    public var currentStep: GuidedTourStep? {
        guard isRunning, currentStepIndex >= 0, currentStepIndex < steps.count else {
            return nil
        }
        return steps[currentStepIndex]
    }

    public var totalSteps: Int { steps.count }
    public var canGoBack: Bool { currentStepIndex > 0 }
    public var isLastStep: Bool { currentStepIndex >= steps.count - 1 }

    private func normalizedOwner(_ ownerId: String) -> String {
        let trimmed = ownerId.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "guest_local" : trimmed
    }

    private func tourStatusKey(for ownerId: String) -> String {
        "scrollingo.tour.status.\(normalizedOwner(ownerId))"
    }

    public func status(for ownerId: String) -> GuidedTourStatus {
        let raw = userDefaults.string(forKey: tourStatusKey(for: ownerId))
        return raw.flatMap(GuidedTourStatus.init(rawValue:)) ?? .notStarted
    }

    public func startOverviewTour(
        for ownerId: String,
        startingAt target: GuidedTourTargetID = .homeHeroOverview,
        isReplay: Bool = false
    ) {
        guard !onboardingStore.isPresentingAnyOnboarding else { return }
        let normalized = normalizedOwner(ownerId)
        let matchedIndex = steps.firstIndex(where: { $0.primaryTarget == target }) ?? 0

        activeOwnerId = normalized
        currentStepIndex = matchedIndex
        isReplayMode = isReplay
        isRunning = true
        if let step = currentStep {
            requestedTab = step.targetTab
        }
        stateVersion += 1
    }

    public func advanceStep() {
        guard isRunning else { return }
        if currentStepIndex < steps.count - 1 {
            currentStepIndex += 1
            if let step = currentStep {
                requestedTab = step.targetTab
            }
            stateVersion += 1
        } else {
            completeTour()
        }
    }

    public func previousStep() {
        guard isRunning, currentStepIndex > 0 else { return }
        currentStepIndex -= 1
        if let step = currentStep {
            requestedTab = step.targetTab
        }
        stateVersion += 1
    }

    public func skipTour() {
        if let ownerId = activeOwnerId {
            if !(isReplayMode && status(for: ownerId) == .completed) {
                userDefaults.set(GuidedTourStatus.skipped.rawValue, forKey: tourStatusKey(for: ownerId))
            }
        }
        endRunningSession()
    }

    public func completeTour() {
        if let ownerId = activeOwnerId {
            userDefaults.set(GuidedTourStatus.completed.rawValue, forKey: tourStatusKey(for: ownerId))
        }
        endRunningSession()
    }

    public func resetTransientState() {
        endRunningSession()
    }

    private func endRunningSession() {
        isRunning = false
        isReplayMode = false
        currentStepIndex = 0
        activeOwnerId = nil
        requestedTab = nil
        stateVersion += 1
    }
}

/// Lớp phủ Spotlight hướng dẫn thao tác từng bước trực tiếp trên giao diện thật của Scrollingo (tham khảo EduPetal)
public struct GuidedTourOverlayView: View {
    public let step: GuidedTourStep
    public let totalSteps: Int
    public let canGoBack: Bool
    public let isLastStep: Bool
    public let anchors: [GuidedTourTargetID: Anchor<CGRect>]
    public let onPrevious: () -> Void
    public let onNextOrComplete: () -> Void
    public let onSkip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        step: GuidedTourStep,
        totalSteps: Int,
        canGoBack: Bool,
        isLastStep: Bool,
        anchors: [GuidedTourTargetID: Anchor<CGRect>],
        onPrevious: @escaping () -> Void,
        onNextOrComplete: @escaping () -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.step = step
        self.totalSteps = totalSteps
        self.canGoBack = canGoBack
        self.isLastStep = isLastStep
        self.anchors = anchors
        self.onPrevious = onPrevious
        self.onNextOrComplete = onNextOrComplete
        self.onSkip = onSkip
    }

    public var body: some View {
        GeometryReader { safeProxy in
            let safeTop: CGFloat = safeProxy.safeAreaInsets.top
            let safeBottom: CGFloat = safeProxy.safeAreaInsets.bottom

            GeometryReader { fullProxy in
                spotlightContent(in: fullProxy, safeTop: safeTop, safeBottom: safeBottom)
            }
            .ignoresSafeArea()
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) {
            onSkip()
        }
        .onChange(of: step.id) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                AudioService.shared.playSoundEffect(.bubblePop)
            }
        }
    }

    private func spotlightContent(in fullProxy: GeometryProxy, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let spotlightRect: CGRect = resolvedHighlightRect(in: fullProxy, safeTop: safeTop)
        let topEdgePadding: CGFloat = safeTop + 12
        let bottomEdgePadding: CGFloat = safeBottom + 76
        let fullHeight: CGFloat = fullProxy.size.height
        let fullWidth: CGFloat = fullProxy.size.width
        let availableBelow: CGFloat = fullHeight - bottomEdgePadding - (spotlightRect.maxY + 12)
        let availableAbove: CGFloat = (spotlightRect.minY - 12) - topEdgePadding
        let showTooltipBelow: Bool = availableBelow >= availableAbove
        let maxTopSpacer: CGFloat = max(topEdgePadding, fullHeight - bottomEdgePadding - 235)
        let topSpacerHeight: CGFloat = min(max(spotlightRect.maxY + 12, topEdgePadding), maxTopSpacer)
        let maxBottomSpacer: CGFloat = max(bottomEdgePadding, fullHeight - topEdgePadding - 235)
        let bottomSpacerHeight: CGFloat = min(max(bottomEdgePadding, fullHeight - spotlightRect.minY + 12), maxBottomSpacer)

        return ZStack {
            SpotlightCutoutShape(cutoutRect: spotlightRect, cornerRadius: 20)
                .fill(Color.black.opacity(0.60), style: FillStyle(eoFill: true))
                .contentShape(SpotlightCutoutShape(cutoutRect: spotlightRect, cornerRadius: 20), eoFill: true)
                .onTapGesture {}

            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.streakOrange, lineWidth: 2.5)
                .frame(width: spotlightRect.width, height: spotlightRect.height)
                .position(x: spotlightRect.midX, y: spotlightRect.midY)
                .allowsHitTesting(false)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: spotlightRect)

            VStack(spacing: 0) {
                if showTooltipBelow {
                    Spacer().frame(height: topSpacerHeight)
                    tooltipCard.padding(.horizontal, 16)
                    Spacer(minLength: bottomEdgePadding)
                } else {
                    Spacer(minLength: topEdgePadding)
                    tooltipCard.padding(.horizontal, 16)
                    Spacer().frame(height: bottomSpacerHeight)
                }
            }
            .frame(width: fullWidth, height: fullHeight, alignment: .top)
        }
    }

    private var tooltipCard: some View {
        let mascotMood: ScrollingoMascotMood = isLastStep ? .cheering : (step.index == 0 ? .happy : .curious)

        return VStack(alignment: .leading, spacing: 12) {
            tooltipHeaderRow

            HStack(alignment: .center, spacing: 12) {
                ScrollingoMascotView(width: 52, mood: mascotMood, interactive: true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(step.title)
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(step.body)
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(AppTypography.readingLineSpacing)
                }
            }

            tooltipButtonsRow
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.Colors.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.cardBorder, lineWidth: 1.5)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 6)
        .frame(maxWidth: 420)
    }

    private var tooltipHeaderRow: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("Bước \(step.index + 1)/\(totalSteps)")
                .font(AppTypography.metadataLabel)
                .foregroundStyle(Theme.Colors.prepBlue)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.Colors.prepBlueTint)
                .clipShape(Capsule())

            Spacer(minLength: 8)

            Button {
                AudioService.shared.playUISound(.uiTap)
                onSkip()
            } label: {
                Text("Bỏ qua")
                    .font(AppTypography.secondaryButton)
                    .foregroundStyle(Theme.Colors.adaptiveSecondaryText)
                    .padding(.horizontal, 8)
                    .frame(minWidth: 44, minHeight: 36, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("guided_tour_skip_button")
        }
    }

    private var tooltipButtonsRow: some View {
        let nextFill: Color = isLastStep ? Theme.Colors.learningGreen : Theme.Colors.prepBlue
        let nextDepth: Color = isLastStep ? Theme.Colors.learningGreenDepth : Theme.Colors.prepBlueDepth
        let nextTitle: String = isLastStep ? "Hoàn tất" : "Tiếp"
        let nextIcon: String = isLastStep ? "checkmark.circle.fill" : "arrow.right"

        return HStack(spacing: 10) {
            if canGoBack {
                Button {
                    AudioService.shared.playUISound(.uiTap)
                    onPrevious()
                } label: {
                    HStack(spacing: 4) {
                        ScrollingoInlineIcon("chevron.left", size: 13, color: Theme.Colors.adaptivePrimaryText)
                        Text("Quay lại")
                            .font(AppTypography.secondaryButton)
                    }
                    .foregroundStyle(Theme.Colors.adaptivePrimaryText)
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                }
                .buttonStyle(
                    Tactile3DButtonStyle(
                        fillColor: Theme.Colors.surface,
                        depthColor: Theme.Colors.tactileBorderBottom,
                        borderColor: Theme.Colors.cardBorder,
                        cornerRadius: 14,
                        depthHeight: 2.5
                    )
                )
                .accessibilityIdentifier("guided_tour_back_button")
            }

            Spacer(minLength: 0)

            Button {
                AudioService.shared.playUISound(isLastStep ? .mascotCheer : .stepAdvance)
                onNextOrComplete()
            } label: {
                HStack(spacing: 6) {
                    Text(nextTitle)
                        .font(AppTypography.primaryButton)
                    ScrollingoInlineIcon(nextIcon, size: 15, color: .white, accentColor: Color(hex: 0xFFC800))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .frame(minWidth: 112, minHeight: 42)
            }
            .buttonStyle(
                Tactile3DButtonStyle(
                    fillColor: nextFill,
                    depthColor: nextDepth,
                    cornerRadius: 14,
                    depthHeight: 3
                )
            )
            .accessibilityIdentifier("guided_tour_next_button")
        }
        .padding(.top, 2)
    }

    private func resolvedHighlightRect(in proxy: GeometryProxy, safeTop: CGFloat) -> CGRect {
        let padding: CGFloat = 6
        let screenBounds = CGRect(origin: .zero, size: proxy.size)

        if let primaryAnchor = anchors[step.primaryTarget] {
            let rect = proxy[primaryAnchor]
            if rect.width > 12 && rect.height > 12 && screenBounds.intersects(rect) {
                return clampedHighlightRect(rect.insetBy(dx: -padding, dy: -padding), in: proxy.size)
            }
        }
        return fallbackHighlightRect(for: step.fallbackRegion, in: proxy, safeTop: safeTop)
    }

    private func clampedHighlightRect(_ rect: CGRect, in containerSize: CGSize) -> CGRect {
        let minX = max(10, rect.minX)
        let minY = max(10, rect.minY)
        let maxX = min(containerSize.width - 10, rect.maxX)
        let maxY = min(containerSize.height - 10, rect.maxY)
        return CGRect(
            x: minX,
            y: minY,
            width: max(44, maxX - minX),
            height: max(44, maxY - minY)
        )
    }

    private func fallbackHighlightRect(
        for region: GuidedTourFallbackRegion,
        in proxy: GeometryProxy,
        safeTop: CGFloat
    ) -> CGRect {
        let size = proxy.size
        switch region {
        case .upperCard:
            return CGRect(
                x: 16,
                y: safeTop + 60,
                width: max(200, size.width - 32),
                height: min(195, max(135, size.height * 0.23))
            )
        case .middleActions:
            return CGRect(
                x: 16,
                y: safeTop + 210,
                width: max(200, size.width - 32),
                height: 120
            )
        case .lowerContent:
            return CGRect(
                x: 16,
                y: size.height * 0.44,
                width: max(200, size.width - 32),
                height: min(190, max(130, size.height * 0.23))
            )
        }
    }
}

private struct SpotlightCutoutShape: Shape {
    let cutoutRect: CGRect
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        path.addRoundedRect(
            in: cutoutRect,
            cornerSize: CGSize(width: cornerRadius, height: cornerRadius),
            style: .continuous
        )
        return path
    }
}
