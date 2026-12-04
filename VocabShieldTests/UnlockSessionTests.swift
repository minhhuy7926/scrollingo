import Foundation
import Testing
@testable import VocabShield

@Suite("Unlock Session & Emergency Exit Tests")
struct UnlockSessionTests {

    @Test("startUnlockSession sets duration, marks unlocked and expires correctly")
    func testStartUnlockSessionSetsDurationAndExpires() {
        let manager = UnlockSessionManager()
        manager.startUnlockSession(durationMinutes: 15)

        #expect(manager.isUnlocked == true)
        #expect(manager.unlockExpiresAt != nil)
        #expect(manager.remainingMinutes() == 15)
        #expect(manager.checkSessionValidity() == true)
    }

    @Test("stopUnlockSession resets unlock state cleanly")
    func testStopUnlockSessionClearsState() {
        let manager = UnlockSessionManager()
        manager.startUnlockSession(durationMinutes: 15)
        manager.stopUnlockSession()

        #expect(manager.isUnlocked == false)
        #expect(manager.unlockExpiresAt == nil)
        #expect(manager.remainingMinutes() == 0)
        #expect(manager.checkSessionValidity() == false)
    }

    @Test("Past expiration invalidates unlock session")
    func testUnlockSessionExpirationInPast() {
        let manager = UnlockSessionManager()
        manager.startUnlockSession(durationMinutes: 15)

        let futureTime = Date().addingTimeInterval(16 * 60)
        #expect(manager.checkSessionValidity(currentTime: futureTime) == false)
        #expect(manager.remainingMinutes(currentTime: futureTime) == 0)
        #expect(manager.isUnlocked == false)
    }

    @Test("Emergency exit limits to 2 times daily and decrements remaining count")
    func testEmergencyExitDecrementsAndLimitsToTwo() {
        let emergency = EmergencyExitManager()
        emergency.checkAndResetDailyAllowance(currentTime: Date())
        #expect(emergency.remainingCountToday == 2)
        #expect(emergency.canActivateEmergency() == true)

        // First use
        let firstSuccess = emergency.activateEmergency()
        #expect(firstSuccess == true)
        #expect(emergency.isEmergencyActive == true)
        #expect(emergency.remainingCountToday == 1)

        // End current emergency so we can test second usage
        emergency.endEmergency()
        #expect(emergency.canActivateEmergency() == true)

        // Second use
        let secondSuccess = emergency.activateEmergency()
        #expect(secondSuccess == true)
        #expect(emergency.remainingCountToday == 0)

        // Third use attempt should fail
        emergency.endEmergency()
        #expect(emergency.canActivateEmergency() == false)
        let thirdSuccess = emergency.activateEmergency()
        #expect(thirdSuccess == false)
    }

    @Test("Emergency exit validity expires after allotted minutes")
    func testEmergencyExitValidity() {
        let emergency = EmergencyExitManager()
        let now = Date()
        emergency.activateEmergency(currentTime: now)

        #expect(emergency.checkValidity(currentTime: now) == true)

        // Check 16 minutes later
        let later = now.addingTimeInterval(16 * 60)
        #expect(emergency.checkValidity(currentTime: later) == false)
        #expect(emergency.isEmergencyActive == false)
    }

    @Test("UnlockSession V4.1 stores canonical seconds and defaults to 40 minutes reward")
    func testUnlockSessionV41RewardDefaults() {
        let manager = UnlockSessionManager()
        let ruleID = UUID()
        let challengeID = UUID()

        let session = manager.startUnlockSession(
            durationSeconds: 2400, // 40 minutes
            ruleID: ruleID,
            challengeID: challengeID,
            reason: "quizCompleted"
        )

        #expect(manager.isUnlocked == true)
        #expect(session.grantedDurationSeconds == 2400)
        #expect(session.remainingDurationSeconds == 2400)
        #expect(session.appLimitRuleID == ruleID)
        #expect(session.vocabularyChallengeID == challengeID)
        #expect(session.unlockMode == "rewardTime")
        #expect(session.sessionStatus == .active)
        #expect(session.unlockReason == "quizCompleted")

        #expect(manager.remainingMinutes() == 40)
        #expect(manager.remainingSeconds() > 2390)
    }
}
