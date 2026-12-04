import XCTest
import ManagedSettings
import ManagedSettingsUI
@testable import VocabShield

final class ShieldConfigurationTests: XCTestCase {

    override func setUp() {
        super.setUp()
        let store = SharedScreenTimeStore.shared
        store.cancelAllPendingChallenges(reason: "testSetUp")
        store.isPreWarningEnabled = true
        store.preWarningLeadSeconds = 60
        store.shieldQuizQuestionCount = SharedScreenTimeStore.defaultShieldQuizQuestionCount
    }

    func testShieldConfigurationContainsBrandedVocabularyChallengeCopyAndIcon() {
        let dataSource = ScrollingoShieldConfigurationDataSource()
        let config = dataSource.buildShieldConfiguration(appName: "TikTok")

        XCTAssertNotNil(config.icon, "ShieldConfiguration.icon must not be nil so iOS renders the custom branded shield.")
        XCTAssertEqual(config.title?.text, "Scrollingo — ĐẾN GIỜ HỌC RỒI!")
        XCTAssertEqual(
            config.subtitle?.text,
            "Hoàn thành 3 từ vựng để tiếp tục."
        )
        XCTAssertEqual(config.primaryButtonLabel?.text, "Bắt đầu học")
        XCTAssertEqual(config.secondaryButtonLabel?.text, "Đóng")
    }

    func testPreWarningConfigurationAndAutomaticAdjustmentForShortLimits() {
        let store = SharedScreenTimeStore.shared
        store.isPreWarningEnabled = true
        store.preWarningLeadSeconds = 60

        // §4: Ví dụ TikTok 5 phút (300s) -> cảnh báo trước 1 phút (60s)
        XCTAssertEqual(store.effectiveWarningSeconds(forLimitSeconds: 300), 60)

        // §4: Nếu giới hạn ngắn hơn hoặc bằng thời gian cảnh báo (ví dụ 60s <= 60s), tự động điều chỉnh xuống 30s
        XCTAssertEqual(store.effectiveWarningSeconds(forLimitSeconds: 60), 30)

        // Khi tắt cảnh báo -> trả về nil
        store.isPreWarningEnabled = false
        XCTAssertNil(store.effectiveWarningSeconds(forLimitSeconds: 300))

        store.isPreWarningEnabled = true
        let initialWarnCount = store.counter("WARNING_REACHED")
        let initialNotifCount = store.counter("WARNING_NOTIFICATION_REQUESTED")

        store.recordWarningCallback(
            activity: ScreenTimeConstants.limitActivityRawName,
            event: "com.vocabshield.limit.test",
            matchedRuleID: "test-rule",
            leadSeconds: 60
        )
        store.recordWarningNotificationRequested(
            appName: "TikTok",
            leadSeconds: 60,
            body: "Bạn còn khoảng 1 phút trước khi học từ vựng!"
        )

        XCTAssertEqual(store.counter("WARNING_REACHED"), initialWarnCount + 1)
        XCTAssertEqual(store.counter("WARNING_NOTIFICATION_REQUESTED"), initialNotifCount + 1)
        XCTAssertEqual(
            store.string("last_warning_notification_body"),
            "Bạn còn khoảng 1 phút trước khi học từ vựng!"
        )
    }

    func testPreWarningDeduplicationAndQuizActiveGuard() {
        let store = SharedScreenTimeStore.shared
        let ruleID = "warn-guard-\(UUID().uuidString.lowercased())"
        let eventName = "com.vocabshield.limit.\(ruleID)"

        store.clearWarningCycle(ruleID: ruleID)
        XCTAssertFalse(store.hasSentWarningForCurrentCycle(ruleID: ruleID, event: eventName))

        store.markWarningSentForCurrentCycle(ruleID: ruleID, event: eventName)
        XCTAssertTrue(
            store.hasSentWarningForCurrentCycle(ruleID: ruleID, event: eventName),
            "Duplicate warning within the same monitoring cycle must be blocked."
        )

        store.clearWarningCycle(ruleID: ruleID)
        XCTAssertFalse(
            store.hasSentWarningForCurrentCycle(ruleID: ruleID, event: eventName),
            "Clearing warning cycle on threshold/unlock must allow warning in the next cycle."
        )

        XCTAssertFalse(store.shouldSkipWarningBecauseQuizActive(ruleID: ruleID))
        _ = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: Data([0x01, 0x02]),
            appDisplayName: "TikTok",
            monitoringEventID: eventName,
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400
        )
        XCTAssertTrue(
            store.shouldSkipWarningBecauseQuizActive(ruleID: ruleID),
            "Pre-warning must not fire after the vocabulary challenge has already started."
        )
        store.cancelAllPendingChallenges(reason: "testCleanup")
    }

    @MainActor
    func testAutoOpenQuizOnChallengeRefresh() {
        let store = SharedScreenTimeStore.shared
        store.cancelAllPendingChallenges(reason: "testAutoOpenReset")

        let coordinator = ScreenTimeMonitoringCoordinator.shared
        coordinator.activeQuizChallenge = nil

        let ruleID = "auto-open-rule-\(UUID().uuidString.lowercased())"
        let created = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: Data([0x11, 0x22, 0x33]),
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400,
            markPrimaryPressed: true
        )

        let beforeAutoOpenCount = store.counter("QUIZ_AUTO_OPENED")
        coordinator.refreshPendingChallenges(rules: [], autoPresentIfRequested: true)

        XCTAssertEqual(coordinator.activeQuizChallenge?.id, created.id, "Scrollingo must automatically open the 3-question Quiz when a pending challenge is active.")
        XCTAssertEqual(store.counter("QUIZ_AUTO_OPENED"), beforeAutoOpenCount + 1)

        coordinator.activeQuizChallenge = nil
        store.cancelAllPendingChallenges(reason: "testAutoOpenCleanup")
    }

    func testPendingVocabularyChallengeIdempotencyAndStatusLifecycle() {
        let store = SharedScreenTimeStore.shared
        store.cancelAllPendingChallenges(reason: "testReset")

        let ruleID = "test-rule-v9-\(UUID().uuidString.lowercased())"
        let tokenData = Data([0x01, 0x02, 0x03, 0x04])
        let first = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: tokenData,
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400
        )
        let second = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: tokenData,
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400,
            markPrimaryPressed: true
        )

        XCTAssertEqual(first.id, second.id, "Upserting an active challenge for the same ruleID must not create duplicate active challenges.")
        XCTAssertNotNil(second.primaryButtonPressedAt)

        let activeBefore = store.activePendingChallenges().filter { $0.appLimitRuleID == ruleID }
        XCTAssertEqual(activeBefore.count, 1)

        store.updateChallengeStatus(id: first.id, status: .inProgress)
        let inProgress = store.activePendingChallenges().first(where: { $0.id == first.id })
        XCTAssertEqual(inProgress?.challengeStatus, .inProgress)

        store.updateChallengeStatus(id: first.id, status: .completed)
        let activeAfterComplete = store.activePendingChallenges().filter { $0.appLimitRuleID == ruleID }
        XCTAssertTrue(activeAfterComplete.isEmpty, "Completed challenge must no longer appear in activePendingChallenges().")
    }

    func testRuleUnlockWindowPreventsStaleCallbackRelockUntilExpired() {
        let store = SharedScreenTimeStore.shared
        let ruleID = "unlock-window-rule-\(UUID().uuidString.lowercased())"

        XCTAssertFalse(store.isRuleCurrentlyUnlocked(ruleID: ruleID))

        store.setRuleUnlockWindow(ruleID: ruleID, durationSeconds: 2400) // 40 minutes
        XCTAssertTrue(store.isRuleCurrentlyUnlocked(ruleID: ruleID))

        // Khi người dùng đổi cấu hình giới hạn (bật/tắt hoặc sửa thời gian), clearAllRuleUnlockWindows xoá ngay trạng thái unlock cũ
        store.clearAllRuleUnlockWindows()
        XCTAssertFalse(
            store.isRuleCurrentlyUnlocked(ruleID: ruleID),
            "Clearing all unlock windows on rule reconfiguration must exit reward state immediately so the next threshold triggers the Shield."
        )
    }

    @MainActor
    func testCompleteChallengeAndUnlockMarksCompletedAndStarts40MinRewardSession() {
        let store = SharedScreenTimeStore.shared
        store.cancelAllPendingChallenges(reason: "testUnlockReset")

        let ruleID = UUID().uuidString.lowercased()
        let tokenData = Data([0xAA, 0xBB, 0xCC])
        let challenge = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: tokenData,
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400
        )

        let coordinator = ScreenTimeMonitoringCoordinator.shared
        let unlockManager = UnlockSessionManager()

        let result = coordinator.completeChallengeAndUnlock(
            challenge,
            fallbackRule: nil,
            unlockManager: unlockManager
        )

        XCTAssertEqual(result.unlockedAppName, "TikTok")
        XCTAssertEqual(result.grantedSeconds, 2400)
        XCTAssertTrue(store.activePendingChallenges().filter { $0.id == challenge.id }.isEmpty)
        XCTAssertTrue(store.isRuleCurrentlyUnlocked(ruleID: ruleID))
        XCTAssertTrue(unlockManager.isUnlocked)
        XCTAssertEqual(unlockManager.currentSession?.grantedDurationSeconds, 2400)

        store.clearRuleUnlockWindow(ruleID: ruleID)
    }

    @MainActor
    func testEmergencyExitCancelsAllPendingChallengesAndClearsShields() {
        let store = SharedScreenTimeStore.shared
        let ruleID = "emergency-rule-\(UUID().uuidString.lowercased())"
        _ = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: Data([0x99, 0x88]),
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400
        )
        XCTAssertFalse(store.activePendingChallenges().isEmpty)

        let emergencyManager = EmergencyExitManager()
        emergencyManager.activateEmergency()

        XCTAssertTrue(store.activePendingChallenges().isEmpty, "Emergency exit must cancel all active pending challenges without requiring a quiz.")
        emergencyManager.endEmergency()
    }

    @MainActor
    func testQuizNavigationCoordinatorPreventsDuplicateQuizAndLogsV11Events() {
        let store = SharedScreenTimeStore.shared
        store.cancelAllPendingChallenges(reason: "testV11Reset")

        let coordinator = QuizNavigationCoordinator.shared
        coordinator.activeQuizChallenge = nil

        let ruleID = "v11-rule-\(UUID().uuidString.lowercased())"
        let challenge = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: Data([0x44, 0x55]),
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400,
            markPrimaryPressed: true
        )

        let beforeFound = store.counter("PENDING_CHALLENGE_FOUND")
        let beforePresented = store.counter("QUIZ_PRESENTED")

        coordinator.refreshPendingChallenges(rules: [], autoPresentIfRequested: true)
        XCTAssertEqual(coordinator.activeQuizChallenge?.id, challenge.id)
        XCTAssertEqual(store.counter("PENDING_CHALLENGE_FOUND"), beforeFound + 1)
        XCTAssertEqual(store.counter("QUIZ_PRESENTED"), beforePresented + 1)

        // Calling beginQuiz again for the same challenge must not re-present or increment QUIZ_PRESENTED
        coordinator.beginQuiz(for: challenge)
        XCTAssertEqual(store.counter("QUIZ_PRESENTED"), beforePresented + 1)

        coordinator.activeQuizChallenge = nil
        store.cancelAllPendingChallenges(reason: "testV11Cleanup")
    }

    func testShieldActionPrimaryButtonUsesOpenParentalControlsAppAndLogsV14Events() {
        let store = SharedScreenTimeStore.shared
        store.cancelAllPendingChallenges(reason: "testV14Reset")

        let resolved = ScrollingoShieldActionDelegate.resolvePrimaryActionResponse()
        #if DEBUG
        if ShieldActionResponse(rawValue: 3) != nil {
            XCTAssertTrue(
                resolved.isDirectOpenSupported,
                "In DEBUG builds on iOS 26.2+ SDK / iOS 26.5+ runtime, ShieldActionResponse(rawValue: 3) (.openParentalControlsApp) should be used."
            )
            XCTAssertEqual(resolved.response.rawValue, 3)
        } else {
            XCTAssertFalse(resolved.isDirectOpenSupported)
            XCTAssertEqual(resolved.response, .defer)
        }
        #else
        XCTAssertFalse(resolved.isDirectOpenSupported)
        XCTAssertEqual(resolved.response, .defer)
        #endif

        let beforeSaved = store.counter("PENDING_CHALLENGE_SAVED")
        let ruleID = "v14-rule-\(UUID().uuidString.lowercased())"
        let challenge = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: Data([0xAA, 0xBB]),
            appDisplayName: "TikTok",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)",
            requiredQuestionCount: 3,
            rewardDurationSeconds: 2400,
            markPrimaryPressed: true
        )
        XCTAssertEqual(store.counter("PENDING_CHALLENGE_SAVED"), beforeSaved + 1)
        XCTAssertEqual(challenge.appDisplayName, "TikTok")
        XCTAssertNotNil(challenge.primaryButtonPressedAt)

        store.cancelAllPendingChallenges(reason: "testV14Cleanup")
    }

    func testCustomShieldQuizQuestionCountUpdatesConfigurationAndPendingChallenge() {
        let store = SharedScreenTimeStore.shared
        let originalCount = store.shieldQuizQuestionCount
        defer {
            store.shieldQuizQuestionCount = originalCount
            store.cancelAllPendingChallenges(reason: "testV50Cleanup")
        }

        store.shieldQuizQuestionCount = 3
        let dataSource = ScrollingoShieldConfigurationDataSource()
        XCTAssertEqual(
            dataSource.buildShieldConfiguration(appName: "TikTok").subtitle?.text,
            "Hoàn thành 3 từ vựng để tiếp tục."
        )

        store.shieldQuizQuestionCount = 5
        XCTAssertEqual(store.shieldQuizQuestionCount, 5)
        XCTAssertEqual(
            dataSource.buildShieldConfiguration(appName: "TikTok").subtitle?.text,
            "Hoàn thành 5 từ vựng để tiếp tục."
        )

        let ruleID = "v50-count-\(UUID().uuidString.lowercased())"
        let created = store.upsertPendingChallenge(
            ruleID: ruleID,
            tokenData: Data([0x55, 0x66]),
            appDisplayName: "YouTube",
            monitoringEventID: "com.vocabshield.limit.\(ruleID)"
        )
        XCTAssertEqual(created.requiredQuestionCount, 5)

        store.shieldQuizQuestionCount = 8
        store.updatePendingChallengesQuestionCount(8)
        let refreshed = store.activePendingChallenges().first(where: { $0.id == created.id })
        XCTAssertEqual(refreshed?.requiredQuestionCount, 8)

        store.shieldQuizQuestionCount = 0
        XCTAssertEqual(store.shieldQuizQuestionCount, 1)
        store.shieldQuizQuestionCount = 99
        XCTAssertEqual(store.shieldQuizQuestionCount, 10)
    }
}
