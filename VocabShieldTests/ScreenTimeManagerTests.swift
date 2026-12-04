import Foundation
import Testing
@testable import VocabShield

private final class MockMonitoringBackend: MonitoringBackend {
    var isAuthorized: Bool = true
    var activeActivities: Set<String> = []
    var startLimitCallCount: Int = 0
    var stopCallCount: Int = 0
    var lastStartedConfiguration: MonitoringConfiguration?

    func registeredActivityNames() -> Set<String> {
        activeActivities
    }

    func startLimitMonitoring(_ configuration: MonitoringConfiguration) throws {
        startLimitCallCount += 1
        lastStartedConfiguration = configuration
        activeActivities.insert(MonitoringConfiguration.activityName)
    }

    func startRewardMonitoring(seconds: Int, tokensData: [Data], eventName: String, activityName: String) throws {
        activeActivities.insert(activityName)
    }

    func startEmergencyMonitoring(durationSeconds: Int) throws {
        activeActivities.insert(ScreenTimeConstants.emergencyActivityRawName)
    }

    func stopMonitoring(activities: [String]) {
        stopCallCount += 1
        for act in activities {
            activeActivities.remove(act)
        }
    }
}

@Suite("Screen Time Manager & Idempotent Monitoring Coordinator Tests")
struct ScreenTimeManagerTests {

    let manager = ScreenTimeManager.shared

    @Test("validateDailyLimit enforces boundaries strictly between 5 and 180 minutes")
    func testValidateDailyLimitBoundaries() {
        let prevDevMode = manager.isDeveloperTestMode
        manager.isDeveloperTestMode = false
        defer { manager.isDeveloperTestMode = prevDevMode }

        #expect(manager.validateDailyLimit(minutes: 5) == true)
        #expect(manager.validateDailyLimit(minutes: 30) == true)
        #expect(manager.validateDailyLimit(minutes: 180) == true)

        #expect(manager.validateDailyLimit(minutes: 4) == false)
        #expect(manager.validateDailyLimit(minutes: 0) == false)
        #expect(manager.validateDailyLimit(minutes: -10) == false)
        #expect(manager.validateDailyLimit(minutes: 181) == false)
        #expect(manager.validateDailyLimit(minutes: 300) == false)
    }

    @Test("Default constants match PRD specifications")
    func testDefaultConstants() {
        #expect(ScreenTimeManager.minDailyLimitMinutes == 5)
        #expect(ScreenTimeManager.maxDailyLimitMinutes == 180)
        #expect(ScreenTimeManager.defaultDailyLimitMinutes == 30)
    }

    @Test("Reconciliation marks disabled rules accurately and requires real token")
    func testReconciliationDisabledAndTokenlessRule() {
        let disabledRule = AppLimitRule(
            appDisplayName: "TikTok",
            dailyLimitMinutes: 30,
            isEnabled: false,
            desiredStateRaw: "disabled"
        )
        let reconciled = manager.reconcile(rules: [disabledRule])
        #expect(reconciled.first?.appliedStateRaw == "disabled")

        // Rule without token must never become active
        let tokenlessRule = AppLimitRule(
            appDisplayName: "TikTok",
            applicationTokenData: Data(),
            limitDurationSeconds: 300,
            isEnabled: true
        )
        let reconciledTokenless = manager.reconcile(rules: [tokenlessRule])
        #expect(reconciledTokenless.first?.appliedStateRaw == "pending")
    }

    @Test("Reconciliation flags invalid limit seconds (< 60s) as failed")
    func testReconciliationInvalidLimit() {
        let rule = AppLimitRule(
            appDisplayName: "Instagram",
            limitDurationSeconds: 30,
            rewardDurationSeconds: 2400,
            isEnabled: true,
            desiredStateRaw: "monitoring"
        )

        let reconciled = manager.reconcile(rules: [rule])
        #expect(reconciled.first?.appliedStateRaw == "failed")
    }

    @Test("AppLimitRule supports rewardTime mode and sessionReset mode")
    func testAppLimitRuleModes() {
        let rewardRule = AppLimitRule(
            appDisplayName: "TikTok",
            limitDurationSeconds: 300,
            rewardDurationSeconds: 2400,
            limitModeRaw: "rewardTime"
        )
        #expect(rewardRule.limitMode == .rewardTime)
        #expect(rewardRule.limitMode.title == "Thưởng thời gian")
        #expect(rewardRule.limitMode.isSupportedByAppleAPI == true)

        let sessionRule = AppLimitRule(
            appDisplayName: "Instagram",
            limitDurationSeconds: 60,
            rewardDurationSeconds: 1800,
            limitModeRaw: "sessionReset"
        )
        #expect(sessionRule.limitMode == .sessionReset)
        #expect(sessionRule.limitMode.title == "Đặt lại theo phiên")
        #expect(sessionRule.limitMode.isSupportedByAppleAPI == false)

        // Verify 1 minute does NOT become 60 minutes bug
        #expect(sessionRule.limitDurationSeconds == 60)
        #expect(sessionRule.limitMinutes == 1)
        #expect(sessionRule.limitSecondsRemainder == 0)

        sessionRule.limitMode = .rewardTime
        #expect(sessionRule.limitModeRaw == "rewardTime")
    }

    @MainActor
    @Test("TC01-TC08: ScreenTimeMonitoringCoordinator is idempotent and prevents duplicate re-registration")
    func testIdempotentCoordinatorLifecycle() {
        let suiteName = "com.vocabshield.tests.\(UUID().uuidString)"
        let testStore = SharedScreenTimeStore(suiteName: suiteName)
        let backend = MockMonitoringBackend()
        let coordinator = ScreenTimeMonitoringCoordinator(backend: backend, store: testStore)

        let ruleID = UUID()
        let fakeTokenData = Data([0x62, 0x70, 0x6C, 0x69, 0x73, 0x74, 0x01, 0x02])
        let input = MonitoringRuleInput(
            ruleID: ruleID,
            tokenData: fakeTokenData,
            thresholdSeconds: 120,
            isEnabled: true
        )

        // TC01: First registration starts monitoring once
        let firstOutcome = coordinator.sync(inputs: [input], reason: .ruleAdded)
        #expect(firstOutcome == .started(revision: 1))
        #expect(backend.startLimitCallCount == 1)
        #expect(backend.stopCallCount == 0)
        #expect(testStore.counter("START_MONITORING_SUCCESS") == 1)

        // TC02-TC05 & TC08: 5 subsequent sync calls with unchanged configuration MUST skip without stopping or restarting
        for _ in 0..<5 {
            let repeatOutcome = coordinator.sync(inputs: [input], reason: .appLaunch)
            #expect(repeatOutcome == .skippedUnchanged)
        }
        #expect(backend.startLimitCallCount == 1)
        #expect(backend.stopCallCount == 0)
        #expect(testStore.counter("START_MONITORING_SKIPPED_UNCHANGED") == 5)

        // TC06-TC07: Changing threshold from 120s to 300s creates revision 2 and re-registers
        let updatedInput = MonitoringRuleInput(
            ruleID: ruleID,
            tokenData: fakeTokenData,
            thresholdSeconds: 300,
            isEnabled: true
        )
        let secondOutcome = coordinator.sync(inputs: [updatedInput], reason: .ruleEdited)
        #expect(secondOutcome == .started(revision: 2))
        #expect(backend.startLimitCallCount == 2)
        #expect(backend.stopCallCount == 1)
        #expect(testStore.appliedRevision == 2)
    }

    @Test("TC09-TC10 & Fingerprint determinism: Order-independent fingerprint and token requirement")
    func testConfigurationFingerprintAndTokenRequirement() {
        let idA = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let idB = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let inputA = MonitoringRuleInput(ruleID: idA, tokenData: Data([0x01]), thresholdSeconds: 120, isEnabled: true)
        let inputB = MonitoringRuleInput(ruleID: idB, tokenData: Data([0x02]), thresholdSeconds: 180, isEnabled: true)
        let tokenless = MonitoringRuleInput(ruleID: UUID(), tokenData: Data(), thresholdSeconds: 120, isEnabled: true)

        #expect(MonitoringConfiguration.isMonitorable(tokenless) == false)

        let configAB = MonitoringConfiguration.make(from: [inputA, inputB, tokenless])
        let configBA = MonitoringConfiguration.make(from: [inputB, inputA])
        #expect(configAB.fingerprint == configBA.fingerprint)
        #expect(configAB.events.count == 2)
        #expect(MonitoringConfiguration.includesPastActivity == false)
    }

    @Test("SharedScreenTimeStore records events, counters, event targets and diagnostics accurately")
    func testSharedScreenTimeStore() {
        let suiteName = "com.vocabshield.tests.store.\(UUID().uuidString)"
        let store = SharedScreenTimeStore(suiteName: suiteName)
        store.recordEvent(name: "TEST_EVENT", details: "Unit testing diagnostics")

        let logs = store.getDiagnosticLogs()
        #expect(logs.contains(where: { $0.contains("TEST_EVENT") && $0.contains("Unit testing diagnostics") }))

        store.setLastThresholdReached(eventName: "test_threshold_event")
        #expect(store.getLastEventTime(name: "THRESHOLD_REACHED") != nil)

        store.setLastShieldApplied(count: 3)
        #expect(store.getLastEventTime(name: "SHIELD_APPLIED") != nil)

        store.setLastMonitoringStart(count: 2, minutes: 15)
        #expect(store.getLastEventTime(name: "START_MONITORING") != nil)

        store.setLastUnlockGranted(seconds: 2400)
        #expect(store.getLastEventTime(name: "UNLOCK_GRANTED") != nil)
    }

    @Test("AppLimitRule canonical seconds math and preset boundary verification")
    func testAppLimitRuleCanonicalSecondsMath() {
        let rule1m = AppLimitRule(appDisplayName: "TikTok", limitMinutes: 1, limitSeconds: 0, rewardMinutes: 40)
        #expect(rule1m.limitDurationSeconds == 60)
        #expect(rule1m.limitMinutes == 1)
        #expect(rule1m.limitSecondsRemainder == 0)
        #expect(rule1m.formattedLimitTime == "01 phút 00 giây")

        let rule2m30s = AppLimitRule(appDisplayName: "Instagram", limitMinutes: 2, limitSeconds: 30, rewardMinutes: 40)
        #expect(rule2m30s.limitDurationSeconds == 150)
        #expect(rule2m30s.limitMinutes == 2)
        #expect(rule2m30s.limitSecondsRemainder == 30)
        #expect(rule2m30s.formattedLimitTime == "02 phút 30 giây")

        let rule60m = AppLimitRule(appDisplayName: "YouTube", limitMinutes: 60, limitSeconds: 0, rewardMinutes: 60)
        #expect(rule60m.limitDurationSeconds == 3600)
        #expect(rule60m.limitMinutes == 60)
        #expect(rule60m.limitSecondsRemainder == 0)
    }

    @Test("Screen Time Extension classes instantiate and configure cleanly")
    func testScreenTimeExtensions() {
        let monitor = ScrollingoDeviceActivityMonitor()
        #expect(type(of: monitor) == ScrollingoDeviceActivityMonitor.self)

        let configSource = ScrollingoShieldConfigurationDataSource()
        #expect(ScrollingoShieldConfigurationDataSource.brandDisplayName == "Scrollingo")
        #expect(type(of: configSource) == ScrollingoShieldConfigurationDataSource.self)

        let actionDelegate = ScrollingoShieldActionDelegate()
        #expect(type(of: actionDelegate) == ScrollingoShieldActionDelegate.self)
    }
}
